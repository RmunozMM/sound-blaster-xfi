/// Traduce los códigos que entrega la perilla de la X-Fi.
public struct Perilla: Sendable {
    private var ultimoGiro = -Double.infinity

    public init() {}

    public mutating func interpretar(codigo: UInt8, en segundos: Double) -> Tecla? {
        switch codigo {
        case 0x10, 0x0f:
            ultimoGiro = segundos
            return codigo == 0x10 ? .subir : .bajar
        case 0x0d:
            // Al girar rápido se cuela algún 0x0d que no es una pulsación.
            return segundos - ultimoGiro > 0.3 ? .silencio : nil
        default:
            return nil
        }
    }
}
