public enum Tecla: Sendable { case subir, bajar, silencio }

/// Interpreta el `data1` de un evento de tecla multimedia de macOS.
public func leerTecla(data1: Int) -> (tecla: Tecla, presionada: Bool)? {
    let tecla: Tecla
    switch (data1 & 0xFFFF0000) >> 16 {
    case 0: tecla = .subir
    case 1: tecla = .bajar
    case 7: tecla = .silencio
    default: return nil
    }
    return (tecla, (data1 & 0xFF00) >> 8 == 0x0A)
}

/// El volumen que lleva la app cuando la salida elegida no tiene uno.
public struct VolumenPropio: Sendable {
    public var nivel: Float
    public var silencio = false

    public init(nivel: Float) { self.nivel = nivel }

    public mutating func pulsar(_ tecla: Tecla, paso: Float = 1 / 16) {
        switch tecla {
        case .silencio:
            silencio.toggle()
        case .subir, .bajar:
            silencio = false
            nivel = min(1, max(0, nivel + (tecla == .subir ? paso : -paso)))
        }
    }
}
