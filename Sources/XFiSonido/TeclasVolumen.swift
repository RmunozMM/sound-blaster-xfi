import AppKit
import XFiDSP

/// Intercepta las teclas de volumen. Necesita el permiso de Accesibilidad.
@MainActor
final class TeclasVolumen {
    /// Devuelve true si la app se quedó con la tecla; si no, sigue su camino normal.
    var alPulsar: (Tecla, Bool) -> Bool = { _, _ in false }
    private var puerto: CFMachPort?
    private var fuente: CFRunLoopSource?

    var escuchando: Bool { puerto != nil }

    /// Pide el permiso si falta. Se puede llamar de nuevo hasta que resulte.
    func iniciar(pedirPermiso: Bool) {
        guard puerto == nil else { return }
        let opciones = ["AXTrustedCheckOptionPrompt": pedirPermiso] as CFDictionary
        guard AXIsProcessTrustedWithOptions(opciones) else { return }

        let definidoPorSistema = CGEventMask(1) << 14   // NX_SYSDEFINED
        puerto = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                   eventsOfInterest: definidoPorSistema, callback: { _, tipo, evento, yo in
            let teclas = Unmanaged<TeclasVolumen>.fromOpaque(yo!).takeUnretainedValue()
            // Corre en el hilo principal porque la fuente se agrega a su run loop.
            return MainActor.assumeIsolated { teclas.atender(tipo, evento) }
                ? nil : Unmanaged.passUnretained(evento)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let puerto else { return }
        fuente = CFMachPortCreateRunLoopSource(nil, puerto, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), fuente, .commonModes)
    }

    func detener() {
        if let fuente { CFRunLoopRemoveSource(CFRunLoopGetMain(), fuente, .commonModes) }
        if let puerto { CFMachPortInvalidate(puerto) }
        fuente = nil
        puerto = nil
    }

    private func atender(_ tipo: CGEventType, _ evento: CGEvent) -> Bool {
        // macOS desactiva la escucha si tarda; se vuelve a activar.
        if tipo == .tapDisabledByTimeout || tipo == .tapDisabledByUserInput {
            if let puerto { CGEvent.tapEnable(tap: puerto, enable: true) }
            return false
        }
        guard let e = NSEvent(cgEvent: evento), e.type == .systemDefined, e.subtype.rawValue == 8,
              let (tecla, presionada) = leerTecla(data1: e.data1) else { return false }
        return alPulsar(tecla, presionada)
    }
}
