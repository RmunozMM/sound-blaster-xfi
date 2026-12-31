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
                let mac = volumenDelMac(ignorando: motor.xfi)
                print("Volumen del Mac:", mac.volumen.map { "\($0)" } ?? "sin control", "silencio:", mac.silencio)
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
        if modelo.activo && modelo.mandaLaApp {
            Text(modelo.volumenPropio.silencio ? "0 %" : "\(Int((modelo.volumenPropio.nivel * 100).rounded())) %")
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

    /// El volumen propio se usa cuando la salida elegida no tiene control.
    @Published var volumenPropio = VolumenPropio(nivel: guardado("volumen", 0.5))
    @Published var mandaLaApp = false
    @Published var faltaPermisoTeclas = false

    private let motor = Motor()
    private let teclas = TeclasVolumen()
    private let indicador = Indicador()
    private let perilla = LectorPerilla()
    private var reloj: Timer?
    private var segundosSinSeñal = 0.0
    private var vueltas = 0
    private var picoReciente: Float = 0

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

    private var vigia: Timer?
    /// El interruptor. Encendida, sigue a la salida elegida en el Mac.
    @Published var habilitada = true

    /// Con la X-Fi elegida como salida se activa sola: sin la app sonaría al
    /// máximo de la tarjeta y las teclas de volumen no harían nada.
    init() {
        Task { @MainActor in revisarSalida() }
        // El aviso llega al instante; el reloj cubre una tarjeta que tarda en aparecer.
        var salida = direccion(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &salida, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.revisarSalida() }
        }
        vigia = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.revisarSalida() }
        }
    }

    private func revisarSalida() {
        let tarjeta = buscarXFi()
        let esLaSalida = tarjeta.map { salidaElegida() == $0 } ?? false
        let procesar = debeProcesar(habilitada: habilitada, xfiEsLaSalida: esLaSalida)
        if procesar && !activo { activar() }
        if !procesar && activo { detener("") }
        if !activo {
            let motivo = !habilitada ? "Apagada"
                : tarjeta == nil ? "La X-Fi no está conectada"
                : !esLaSalida ? "En espera: la salida del Mac es otra, y suena por ahí"
                : mensaje
            if mensaje != motivo { mensaje = motivo }
        }
    }

    func habilitar(_ valor: Bool) {
        habilitada = valor
        revisarSalida()
    }

    /// Pregunta antes de apagar o salir si la X-Fi va a quedar sonando sin control.
    func confirmarSoltar() -> Bool {
        guard debeAvisarAntesDeSoltar(activo: activo, xfiEsLaSalida: salidaElegida() == motor.xfi) else { return true }
        let aviso = NSAlert()
        aviso.alertStyle = .warning
        aviso.messageText = "La X-Fi quedará sonando al máximo"
        aviso.informativeText = "Sin XFi Sonido la tarjeta no tiene control de volumen. Baja la perilla de los parlantes o elige otra salida antes de continuar."
        aviso.addButton(withTitle: "Cancelar")
        aviso.addButton(withTitle: "Continuar")
        NSApp.activate(ignoringOtherApps: true)
        return aviso.runModal() == .alertSecondButtonReturn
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
            teclas.alPulsar = { [weak self] tecla, presionada in self?.pulsar(tecla, presionada) ?? false }
            teclas.iniciar(pedirPermiso: volumenDelMac(ignorando: motor.xfi).volumen == nil)
            perilla.iniciar { [weak self] tecla in _ = self?.pulsar(tecla, true, paso: 1 / 32) }
            segundosSinSeñal = 0
            aplicar()
            reloj = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.vigilar() }
            }
        } catch {
            mensaje = "\(error)"
        }
    }

    private func detener(_ motivo: String) {
        reloj?.invalidate()
        reloj = nil
        teclas.detener()
        perilla.detener()
        motor.detener()
        activo = false
        mensaje = motivo
    }

    private func vigilar() {
        guard buscarXFi() == motor.xfi else { return detener("Se desconectó la X-Fi") }
        teclas.iniciar(pedirPermiso: false)   // por si el permiso se acaba de dar
        motor.asegurarFrecuencia()
        aplicar()
        let pico = motor.estado.withLock { estado in
            defer { estado.pico = 0 }
            return estado.pico
        }
        picoReciente = max(picoReciente, pico)
        vueltas += 1
        if vueltas % 20 == 0 {   // cada 2 segundos
            let volumen = motor.estado.withLock { $0.ajustes.volumen }
            registro.notice("entrada \(self.picoReciente, privacy: .public) ganancia \(volumen, privacy: .public) propio \(self.volumenPropio.nivel, privacy: .public)")
            picoReciente = 0
        }
        segundosSinSeñal = pico > 0 ? 0 : segundosSinSeñal + 0.1
        let nuevo = mensajeDeEstado(segundosSinSenal: segundosSinSeñal,
                                    otrosReproducen: segundosSinSeñal >= 5 && otrosEstanReproduciendo())
        if mensaje != nuevo { mensaje = nuevo }
    }

    private func pulsar(_ tecla: Tecla, _ presionada: Bool, paso: Float = 1 / 16) -> Bool {
        // Si la salida elegida tiene volumen propio, las teclas son de ella.
        guard activo, volumenDelMac(ignorando: motor.xfi).volumen == nil else { return false }
        if presionada {
            registro.notice("tecla \(String(describing: tecla), privacy: .public)")
            volumenPropio.pulsar(tecla, paso: paso)
            UserDefaults.standard.set(volumenPropio.nivel, forKey: "volumen")
            aplicar()
            indicador.mostrar(nivel: volumenPropio.nivel, silencio: volumenPropio.silencio)
        }
        return true
    }

    private func aplicar() {
        guard activo else { return }
        let mac = volumenDelMac(ignorando: motor.xfi)
        var ajustes = Ajustes()
        ajustes.procesar = procesar
        ajustes.ecualizador = ecualizador
        ajustes.bandas = bandas
        ajustes.graves = Float(graves)
        let sinControl = mac.volumen == nil
        if mandaLaApp != sinControl { mandaLaApp = sinControl }
        let falta = sinControl && !teclas.escuchando
        if faltaPermisoTeclas != falta { faltaPermisoTeclas = falta }
        ajustes.volumen = ganancia(volumenMac: mac.volumen ?? volumenPropio.nivel,
                                   silencio: sinControl ? volumenPropio.silencio : mac.silencio,
                                   nivelMaximo: Float(nivelMaximo))
        let nuevos = ajustes
        motor.estado.withLock { $0.ajustes = nuevos }
    }
}

struct Panel: View {
    @ObservedObject var modelo: Modelo
    var abrirConfiguracion: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Usar XFi Sonido con la X-Fi", isOn: Binding(get: { modelo.habilitada }, set: { if $0 || modelo.confirmarSoltar() { modelo.habilitar($0) } }))
                .toggleStyle(.switch)
            Text(modelo.mensaje).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if modelo.activo && modelo.mandaLaApp {
                if modelo.faltaPermisoTeclas {
                    Text("Para usar las teclas de volumen, activa XFi Sonido en Ajustes → Privacidad y seguridad → Accesibilidad.")
                        .font(.caption).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(modelo.volumenPropio.silencio ? "Volumen: silencio"
                         : "Volumen: \(Int((modelo.volumenPropio.nivel * 100).rounded())) %")
                }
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
                Button("Salir") { if modelo.confirmarSoltar() { NSApplication.shared.terminate(nil) } }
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
