import Foundation

/// Ganancias en dB, una por banda. Es un valor sin memoria dinámica, apto para el hilo de audio.
public typealias Bandas = SIMD16<Float>

public enum Perfil: String, CaseIterable, Sendable {
    case plano = "Plano", edifier = "Edifier", edifierSuave = "Edifier suave", voz = "Voz", graves = "Graves", noche = "Noche"

    /// Las diez del ecualizador Dolby Atmos de los teléfonos Sony
    /// (sony.com/electronics/support/articles/00241283).
    public static let frecuencias: [Double] = [47, 230, 470, 840, 1300, 2300, 3800, 5800, 9000, 14000]
    public static let limite: Float = 12

    public var bandas: Bandas {
        let db: [Float] = switch self {
        case .plano: []
        case .edifier: [1, 1, -2, -1, 0, 0, 0, 1, 2, 3]
        case .edifierSuave: [1, 1, -2, -1, 0, 0, 0, 0, 0, 0]
        case .voz: [-3, -2, 0, 1, 2, 3, 2, 1, 0, 0]
        case .graves: [4, 4, -1, -1, 0, 0, 0, 0, 1, 2]
        case .noche: [-2, 0, 0, 0, 1, 1, 0, 0, -1, -2]
        }
        var bandas = Bandas()
        for (i, valor) in db.enumerated() { bandas[i] = valor }
        return bandas
    }
}

func filtro(banda i: Int, _ bandas: Bandas, fs: Double) -> Biquad {
    // Las dos primeras van más anchas para cubrir el hueco entre 47 y 230 Hz.
    .campana(Perfil.frecuencias[i], db: Double(bandas[i]), q: i < 2 ? 0.8 : 1.41, fs: fs)
}

/// Respuesta del ecualizador en dB a una frecuencia, para dibujar la curva.
public func curva(_ bandas: Bandas, en hz: Double, fs: Double) -> Double {
    Perfil.frecuencias.indices.reduce(0) { $0 + filtro(banda: $1, bandas, fs: fs).ganancia(en: hz, fs: fs) }
}
