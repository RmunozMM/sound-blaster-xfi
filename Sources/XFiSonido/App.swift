import CoreAudio
import SwiftUI
import os
import XFiDSP

@main
struct Principal {
    static func main() {
        // Comprueba tarjeta, permisos y canales sin desviar el audio.
        if CommandLine.arguments.contains("--revisar") {
            let motor = Motor()
            do {
                try motor.preparar()
                print("Entradas:", motor.canales(kAudioObjectPropertyScopeInput))
                print("Salidas:", motor.canales(kAudioObjectPropertyScopeOutput))
                let v = volumen(de: motor.virtual)
                print("Volumen de XFi Sonido:", v.volumen, "silencio:", v.silencio)
                motor.detener()
            } catch {
                print(error)
                motor.detener()
                exit(1)
            }
            return
        }
        // Dos copias se capturarían el audio una a la otra.
        let otras = NSRunningApplication.runningApplications(withBundleIdentifier: "cl.rmunoz.xfisonido")
            .filter { $0.processIdentifier != getpid() }
        if !otras.isEmpty { return }
        XFiSonidoApp.main()
    }
}

struct XFiSonidoApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado

    var body: some Scene {
        MenuBarExtra {
            Panel(modelo: delegado.modelo, abrirConfiguracion: { delegado.mostrarConfiguracion() })
        } label: {
            Icono(modelo: delegado.modelo)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct Icono: View {
    @ObservedObject var modelo: Modelo

    var body: some View {
        Image(systemName: modelo.activo ? "hifispeaker.fill" : "hifispeaker")
        if modelo.activo {
            Text("\(modelo.porcentaje) %")
        }
    }
}

/// Para diagnosticar: log stream --predicate 'subsystem == "cl.rmunoz.xfisonido"'
private let registro = Logger(subsystem: "cl.rmunoz.xfisonido", category: "audio")

@MainActor
final class Modelo: ObservableObject {
    @Published var activo = false
    @Published var mensaje = "Detenido"
    @Published var procesar = true { didSet { aplicar() } }
    @Published var ecualizador = guardado("ecualizador", true) { didSet { guardar("ecualizador", ecualizador) } }
    @Published var bandas = bandasGuardadas() { didSet { guardar("bandasDolby", (0..<10).map { Double(bandas[$0]) }) } }
    @Published var graves = guardado("graves", 0.5) { didSet { guardar("graves", graves) } }
    @Published var nivelMaximo = guardado("nivelMaximo", 1.0) { didSet { guardar("nivelMaximo", nivelMaximo) } }

    /// El volumen que muestra la barra del Mac para XFi Sonido.
    @Published var porcentaje = 0
    /// El interruptor. Encendida, procesa mientras el Mac apunte a XFi Sonido.
    @Published var habilitada = true

    private let motor = Motor()
    private let indicador = Indicador()
    private let perilla = LectorPerilla()
    private var reloj: Timer?
    private var vigia: Timer?
    private var segundosSinSeñal = 0.0
    private var vueltas = 0
    private var picoReciente: Float = 0

    /// Lo visto en la pasada anterior, para saber qué cambió. Los cambios que
    /// hace la app se anotan aquí al hacerlos, así no parecen de la persona.
    private var salidaVista: AudioObjectID?
    private var avisosVistos: AudioObjectID?
    private var habiaXFi = false
    /// Cambios pedidos que el sistema aún no refleja.
    private var salidaPendiente: (id: AudioObjectID, hasta: TimeInterval)?
    private var avisosPendientes: (id: AudioObjectID, hasta: TimeInterval)?
    /// El aparato virtual al que ya se le repuso el volumen.
    private var virtualRepuesto: AudioObjectID?
    private var reintentarDesde: TimeInterval = 0
    private var ultimaFueXFi = guardado("ultimaFueXFi", true) {
        didSet { UserDefaults.standard.set(ultimaFueXFi, forKey: "ultimaFueXFi") }
    }

    private static func guardado<T>(_ clave: String, _ porDefecto: T) -> T {
        UserDefaults.standard.object(forKey: clave) as? T ?? porDefecto
    }

    private static func bandasGuardadas() -> Bandas {
        guard let valores = UserDefaults.standard.array(forKey: "bandasDolby") as? [Double], valores.count == 10
        else { return Perfil.edifier.bandas }
        var bandas = Bandas()
        for (i, v) in valores.enumerated() { bandas[i] = Float(v) }
        return bandas
    }

    private func guardar(_ clave: String, _ valor: Any) {
        UserDefaults.standard.set(valor, forKey: clave)
        aplicar()
    }

    init() {
        Task { @MainActor in arrancar() }
        escucharAlSistema()
        vigia = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.revisar() }
        }
        // Al despertar se rehace la captura: puede haber quedado detenida.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification,
                                                          object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.detener("")
                self?.revisar()
            }
        }
        // Si el sistema de audio se reinicia se pierden los avisos y los ajustes.
        var reinicio = direccion(kAudioHardwarePropertyServiceRestarted)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &reinicio, .main) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.detener("")
                self?.virtualRepuesto = nil
                self?.escucharAlSistema()
                self?.revisar()
            }
        }
    }

    /// Los avisos llegan al instante; el reloj cubre lo que tarde en aparecer.
    private func escucharAlSistema() {
        for selector in [kAudioHardwarePropertyDefaultOutputDevice,
                         kAudioHardwarePropertyDefaultSystemOutputDevice,
                         kAudioHardwarePropertyDevices] {
            var dir = direccion(selector)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &dir, .main) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.revisar() }
            }
        }
    }

    private func arrancar() {
        reponerVolumen()
        habiaXFi = buscarXFi() != nil
        salidaVista = salidaElegida()
        avisosVistos = salidaDeAvisos()
        let guardada = UserDefaults.standard.string(forKey: "ultimaSalida")
        let actual = salidaVista.flatMap { leerTexto($0, kAudioDevicePropertyDeviceUID) }
        ultimaFueXFi = ultimaTrasAbrir(previa: ultimaFueXFi, salida: clase(salidaVista),
                                       cambioConLaAppCerrada: guardada != nil && guardada != actual)
        anotarSalida()
        cambiarSalidas(.arranque)
        procesarSiCorresponde()
    }

    /// El driver nace al 100 % y no recuerda nada: la app repone su volumen
    /// antes de procesar, al abrirse y cada vez que el aparato reaparece.
    private func reponerVolumen() {
        guard let virtual = buscarSalidaVirtual() else { return virtualRepuesto = nil }
        guard virtual != virtualRepuesto else { return }
        fijarVolumen(Self.guardado("volumen", Float(0.25)), silencio: Self.guardado("silencio", false), en: virtual)
        virtualRepuesto = virtual
    }

    private func guardarVolumen() {
        guard let virtual = virtualRepuesto, virtual == buscarSalidaVirtual() else { return }
        let v = volumen(de: virtual)
        UserDefaults.standard.set(v.volumen, forKey: "volumen")
        UserDefaults.standard.set(v.silencio, forKey: "silencio")
    }

    private func clase(_ d: AudioObjectID?) -> Salida {
        guard let d else { return .otra }
        return d == buscarSalidaVirtual() ? .virtual : d == buscarXFi() ? .xfi : .otra
    }

    private func anotarSalida() {
        guard let salida = salidaVista, let uid = leerTexto(salida, kAudioDevicePropertyDeviceUID) else { return }
        UserDefaults.standard.set(uid, forKey: "ultimaSalida")
    }

    /// Lo que dice el sistema, salvo que aún no refleje un cambio recién pedido.
    private func efectiva(_ actual: AudioObjectID?,
                          _ pendiente: inout (id: AudioObjectID, hasta: TimeInterval)?) -> AudioObjectID? {
        guard let p = pendiente else { return actual }
        if actual == p.id || ProcessInfo.processInfo.systemUptime > p.hasta {
            pendiente = nil
            return actual
        }
        return p.id
    }

    private func revisar() {
        reponerVolumen()
        guardarVolumen()
        let hayXFi = buscarXFi() != nil
        let salida = efectiva(salidaElegida(), &salidaPendiente)
        let cambioSalida = salida != salidaVista
        let antes = habiaXFi
        (salidaVista, avisosVistos, habiaXFi) = (salida, efectiva(salidaDeAvisos(), &avisosPendientes), hayXFi)

        if antes && !hayXFi {
            // Si macOS cambió la salida al desenchufar, no fue una elección.
            cambiarSalidas(.desconexion)
        } else if !antes && hayXFi {
            cambiarSalidas(.reconexion)
        } else {
            if cambioSalida { ultimaFueXFi = clase(salida) != .otra }
            // Se comprueba siempre: no depende de haber visto el cambio.
            cambiarSalidas(.cambioDeSalida)
        }
        if cambioSalida { anotarSalida() }
        procesarSiCorresponde()
    }

    private func cambiarSalidas(_ evento: Evento) {
        let virtual = buscarSalidaVirtual()
        let cambio = decidirSalida(evento, Situacion(
            habilitada: habilitada, salida: clase(salidaVista), avisos: clase(avisosVistos),
            xfiConectada: buscarXFi() != nil, driverInstalado: virtual != nil, ultimaFueXFi: ultimaFueXFi))

        func aparato(_ destino: Destino) -> AudioObjectID? {
            switch destino {
            case .virtual: virtual
            case .parlantesDelMac: parlantesDelMac()
            case .salidaPrincipal: salidaVista
            }
        }
        let hasta = ProcessInfo.processInfo.systemUptime + 1
        if let destino = cambio.salida, let d = aparato(destino) {
            registro.notice("salida → \(String(describing: destino), privacy: .public) (\(String(describing: evento), privacy: .public))")
            fijarSalida(d)
            salidaVista = d
            salidaPendiente = (d, hasta)
            anotarSalida()
        }
        // Va después: «salida principal» es la recién elegida.
        if let destino = cambio.avisos, let d = aparato(destino), d != avisosVistos {
            registro.notice("avisos → \(String(describing: destino), privacy: .public)")
            fijarSalidaDeAvisos(d)
            avisosVistos = d
            avisosPendientes = (d, hasta)
        }
    }

    private func procesarSiCorresponde() {
        let virtual = buscarSalidaVirtual()
        let tarjeta = buscarXFi()
        let esLaSalida = virtual != nil && salidaElegida() == virtual
        let debe = tarjeta != nil && debeProcesar(habilitada: habilitada, salidaEsLaVirtual: esLaSalida)
        if activo && (!debe || !motor.vivo) { detener("") }
        if debe && !activo && ProcessInfo.processInfo.systemUptime >= reintentarDesde { activar() }
        if !activo {
            let motivo = virtual == nil ? "Falta instalar el driver: ejecuta driver/instalar.sh"
                : !habilitada ? "Apagada"
                : tarjeta == nil ? "La X-Fi no está conectada"
                : !esLaSalida ? "En espera: para usar la X-Fi, elige la salida «XFi Sonido»"
                : mensaje
            if mensaje != motivo { mensaje = motivo }
        }
    }

    func habilitar(_ valor: Bool) {
        habilitada = valor
        reintentarDesde = 0
        cambiarSalidas(valor ? .encendido : .apagado)
        procesarSiCorresponde()
    }

    /// Salir desde el panel: el sonido pasa a los parlantes del Mac.
    func salir() {
        habilitar(false)
        NSApplication.shared.terminate(nil)
    }

    /// Vuelve los ajustes de sonido a como vienen. No toca el volumen.
    func restablecer() {
        procesar = true
        ecualizador = true
        bandas = Perfil.edifier.bandas
        graves = 0.5
    }

    private func activar() {
        do {
            // Los ajustes van antes de arrancar, para no sonar un instante al máximo.
            motor.estado.withLock { $0.ajustes.volumen = 0 }
            try motor.iniciar()
            activo = true
            perilla.iniciar { [weak self] tecla in self?.girar(tecla) }
            segundosSinSeñal = 0
            aplicar()
            reloj = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.vigilar() }
            }
        } catch {
            // Sin pausa, crear y destruir la captura volvería a llamar aquí sin parar.
            reintentarDesde = ProcessInfo.processInfo.systemUptime + 2
            mensaje = "\(error)"
        }
    }

    private func detener(_ motivo: String) {
        reloj?.invalidate()
        reloj = nil
        perilla.detener()
        motor.detener()
        activo = false
        mensaje = motivo
    }

    private func vigilar() {
        guard buscarXFi() == motor.xfi else { return revisar() }
        motor.asegurarFrecuencia()
        aplicar()
        let pico = motor.estado.withLock { estado in
            defer { estado.pico = 0 }
            return estado.pico
        }
        picoReciente = max(picoReciente, pico)
        vueltas += 1
        if vueltas % 20 == 0 {   // cada 2 segundos
            let ganancia = motor.estado.withLock { $0.ajustes.volumen }
            registro.notice("entrada \(self.picoReciente, privacy: .public) ganancia \(ganancia, privacy: .public) barra \(self.porcentaje, privacy: .public)")
            picoReciente = 0
        }
        segundosSinSeñal = pico > 0 ? 0 : segundosSinSeñal + 0.1
        let nuevo = mensajeDeEstado(segundosSinSenal: segundosSinSeñal,
                                    otrosReproducen: segundosSinSeñal >= 5 && otrosEstanReproduciendo())
        if mensaje != nuevo { mensaje = nuevo }
    }

    /// La perilla de la tarjeta mueve la barra de volumen del Mac.
    private func girar(_ tecla: Tecla) {
        guard activo else { return }
        let actual = volumen(de: motor.virtual)
        var propio = VolumenPropio(nivel: actual.volumen)
        propio.silencio = actual.silencio
        propio.pulsar(tecla, paso: 1 / 32)
        registro.notice("perilla \(String(describing: tecla), privacy: .public)")
        fijarVolumen(propio.nivel, silencio: propio.silencio, en: motor.virtual)
        aplicar()
        indicador.mostrar(nivel: propio.nivel, silencio: propio.silencio)
    }

    private func aplicar() {
        guard activo else { return }
        let v = volumen(de: motor.virtual)
        var ajustes = Ajustes()
        ajustes.procesar = procesar
        ajustes.ecualizador = ecualizador
        ajustes.bandas = bandas
        ajustes.graves = Float(graves)
        ajustes.volumen = ganancia(volumenMac: v.volumen, silencio: v.silencio, nivelMaximo: Float(nivelMaximo))
        let nuevo = v.silencio ? 0 : Int((v.volumen * 100).rounded())
        if porcentaje != nuevo { porcentaje = nuevo }
        let nuevos = ajustes
        motor.estado.withLock { $0.ajustes = nuevos }
        guardarVolumen()
    }
}

struct Panel: View {
    @ObservedObject var modelo: Modelo
    var abrirConfiguracion: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Usar XFi Sonido con la X-Fi", isOn: Binding(get: { modelo.habilitada }, set: { modelo.habilitar($0) }))
                .toggleStyle(.switch)
            Text(modelo.mensaje).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if modelo.activo {
                Text("Volumen: \(modelo.porcentaje) %")
            }
            Divider()
            Toggle("Mejorar el sonido (apágalo para comparar)", isOn: $modelo.procesar)
            HStack {
                Toggle("Ecualizador", isOn: $modelo.ecualizador)
                Spacer()
                Menu(Perfil.allCases.first { $0.bandas == modelo.bandas }?.rawValue ?? "Personalizado") {
                    ForEach(Perfil.allCases, id: \.self) { perfil in
                        Button(perfil.rawValue) { modelo.bandas = perfil.bandas }
                    }
                }
                .fixedSize()
            }
            .disabled(!modelo.procesar)
            GraficoEQ(bandas: $modelo.bandas)
                .opacity(modelo.procesar && modelo.ecualizador ? 1 : 0.4)
                .allowsHitTesting(modelo.procesar && modelo.ecualizador)
            Text("Potenciador de graves")
            Slider(value: $modelo.graves, in: 0...1).disabled(!modelo.procesar)
            Text("Nivel máximo")
            Slider(value: $modelo.nivelMaximo, in: 0...1)
            Divider()
            Button("Configuración…", action: abrirConfiguracion)
            HStack {
                Button("Restablecer predeterminado") { modelo.restablecer() }
                Spacer()
                Button("Salir") { modelo.salir() }
            }
            Firma()
        }
        .padding(14)
        .frame(width: 400)
    }
}

struct Firma: View {
    var body: some View {
        Text("Versión \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?") · Powered by RMunozM")
            .font(.caption2).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
    }
}
