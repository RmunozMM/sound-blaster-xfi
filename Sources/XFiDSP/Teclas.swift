public enum Tecla: Sendable { case subir, bajar, silencio }

/// Cómo cambia el volumen de XFi Sonido al girar la perilla de la tarjeta.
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
