import Foundation

/// Filtro de segundo orden (fórmulas del "Audio EQ Cookbook" de R. Bristow-Johnson).
struct Biquad: Sendable {
    private var b0, b1, b2, a1, a2: Float
    private var z1: Float = 0, z2: Float = 0

    private init(_ b0: Double, _ b1: Double, _ b2: Double, _ a0: Double, _ a1: Double, _ a2: Double) {
        self.b0 = Float(b0 / a0); self.b1 = Float(b1 / a0); self.b2 = Float(b2 / a0)
        self.a1 = Float(a1 / a0); self.a2 = Float(a2 / a0)
    }

    private static func base(_ hz: Double, _ q: Double, _ fs: Double) -> (cos: Double, alfa: Double) {
        let w = 2 * Double.pi * hz / fs
        return (Foundation.cos(w), sin(w) / (2 * q))
    }

    static func pasaAltos(_ hz: Double, q: Double = 0.7071, fs: Double) -> Biquad {
        let (c, a) = base(hz, q, fs)
        return Biquad((1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + a, -2 * c, 1 - a)
    }

    static func pasaBajos(_ hz: Double, q: Double = 0.7071, fs: Double) -> Biquad {
        let (c, a) = base(hz, q, fs)
        return Biquad((1 - c) / 2, 1 - c, (1 - c) / 2, 1 + a, -2 * c, 1 - a)
    }

    static func campana(_ hz: Double, db: Double, q: Double, fs: Double) -> Biquad {
        let (c, a) = base(hz, q, fs)
        let g = pow(10, db / 40)
        return Biquad(1 + a * g, -2 * c, 1 - a * g, 1 + a / g, -2 * c, 1 - a / g)
    }

    static func repisaBaja(_ hz: Double, db: Double, fs: Double) -> Biquad {
        let (c, a) = base(hz, 0.7071, fs)
        let g = pow(10, db / 40)
        let r = 2 * g.squareRoot() * a
        return Biquad(g * ((g + 1) - (g - 1) * c + r),
                      2 * g * ((g - 1) - (g + 1) * c),
                      g * ((g + 1) - (g - 1) * c - r),
                      (g + 1) + (g - 1) * c + r,
                      -2 * ((g - 1) + (g + 1) * c),
                      (g + 1) + (g - 1) * c - r)
    }

    static func repisaAlta(_ hz: Double, db: Double, fs: Double) -> Biquad {
        let (c, a) = base(hz, 0.7071, fs)
        let g = pow(10, db / 40)
        let r = 2 * g.squareRoot() * a
        return Biquad(g * ((g + 1) + (g - 1) * c + r),
                      -2 * g * ((g - 1) + (g + 1) * c),
                      g * ((g + 1) + (g - 1) * c - r),
                      (g + 1) - (g - 1) * c + r,
                      2 * ((g - 1) - (g + 1) * c),
                      (g + 1) - (g - 1) * c - r)
    }

    /// Cambia la respuesta sin borrar la memoria del filtro, para no chasquear.
    mutating func ajustar(como otro: Biquad) {
        (b0, b1, b2, a1, a2) = (otro.b0, otro.b1, otro.b2, otro.a1, otro.a2)
    }

    func ganancia(en hz: Double, fs: Double) -> Double {
        let w = 2 * Double.pi * hz / fs
        func modulo(_ c0: Float, _ c1: Float, _ c2: Float) -> Double {
            let re = Double(c0) + Double(c1) * cos(w) + Double(c2) * cos(2 * w)
            let im = Double(c1) * sin(w) + Double(c2) * sin(2 * w)
            return (re * re + im * im).squareRoot()
        }
        return 20 * log10(modulo(b0, b1, b2) / modulo(1, a1, a2))
    }

    mutating func pasar(_ x: Float) -> Float {
        let y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2
        z2 = b2 * x - a2 * y
        return y
    }
}
