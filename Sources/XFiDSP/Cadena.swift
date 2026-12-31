public struct Ajustes: Equatable, Sendable {
    /// Apagado, el sonido pasa sin tocar (salvo volumen y limitador), para comparar.
    public var procesar = true
    /// Ganancia final, de 0 a 1.
    public var volumen: Float = 1
    /// Cuánto de los graves virtuales se suma, de 0 a 1.
    public var graves: Float = 0.5
    public var ecualizador = true
    public var bandas = Perfil.edifier.bandas
    public init() {}
    /// Lo que usa el motor hasta recibir el volumen verdadero: silencio.
    public static var deArranque: Ajustes {
        var a = Ajustes()
        a.volumen = 0
        return a
    }
}

/// Procesado estéreo para parlantes pequeños. Trabaja muestra a muestra y no
/// reserva memoria, así que puede usarse desde el hilo de audio.
public struct Cadena: Sendable {
    public var ajustes = Ajustes()

    private let fs: Double
    private var aplicadas = Bandas()
    private var gravesAplicados: Float = 0
    private var izq: Canal
    private var der: Canal
    // Graves virtuales: se aíslan los graves, se generan sus armónicos y se
    // deja solo la zona que un woofer de 4" sí reproduce.
    private var aislar1, aislar2: Biquad
    private var armonicosDesde, armonicosHasta: Biquad
    private var reduccion: Float = 1
    private let recuperacion: Float

    private static let techo: Float = 0.98

    public init(frecuenciaMuestreo fs: Double) {
        self.fs = fs
        izq = Canal(fs: fs)
        der = Canal(fs: fs)
        aislar1 = .pasaBajos(110, fs: fs)
        aislar2 = .pasaBajos(110, fs: fs)
        armonicosDesde = .pasaAltos(80, fs: fs)
        armonicosHasta = .pasaBajos(300, fs: fs)
        recuperacion = Float(1 / (0.2 * fs))   // unos 200 ms
    }

    public mutating func procesar(izquierda: Float, derecha: Float) -> (Float, Float) {
        // Una muestra inválida dejaría los filtros en NaN para siempre.
        var l = izquierda.isFinite ? izquierda : 0
        var r = derecha.isFinite ? derecha : 0

        if ajustes.bandas != aplicadas {
            aplicadas = ajustes.bandas
            for i in Perfil.frecuencias.indices {
                let nuevo = filtro(banda: i, aplicadas, fs: fs)
                izq.bandas[i].ajustar(como: nuevo)
                der.bandas[i].ajustar(como: nuevo)
            }
        }

        if ajustes.graves != gravesAplicados {
            gravesAplicados = ajustes.graves
            let realce = Biquad.repisaBaja(160, db: Double(gravesAplicados) * 10, fs: fs)
            izq.realce.ajustar(como: realce)
            der.realce.ajustar(como: realce)
        }

        // Los filtros corren aunque no se usen, para no chasquear al alternar.
        let graves = aislar2.pasar(aislar1.pasar((l + r) / 2))
        let armonicos = armonicosHasta.pasar(armonicosDesde.pasar(abs(graves))) * ajustes.graves * 2
        let (filtradoL, ecualizadoL) = izq.pasar(l, extra: armonicos)
        let (filtradoR, ecualizadoR) = der.pasar(r, extra: armonicos)
        if ajustes.procesar {
            l = ajustes.ecualizador ? ecualizadoL : filtradoL
            r = ajustes.ecualizador ? ecualizadoR : filtradoR
        }

        l *= ajustes.volumen
        r *= ajustes.volumen

        // Limitador: baja al instante y se recupera de a poco.
        let pico = max(abs(l), abs(r))
        let necesaria = pico > Self.techo ? Self.techo / pico : 1
        reduccion = min(necesaria, reduccion + (1 - reduccion) * recuperacion)
        return (l * reduccion, r * reduccion)
    }
}

private struct Canal: Sendable {
    // Corte de cuarto orden: bajo ~70 Hz el parlante solo distorsiona.
    private var corte1, corte2: Biquad
    var bandas: [Biquad]
    var realce: Biquad

    init(fs: Double) {
        corte1 = .pasaAltos(70, q: 0.5412, fs: fs)
        corte2 = .pasaAltos(70, q: 1.3066, fs: fs)
        realce = .repisaBaja(160, db: 0, fs: fs)
        bandas = Perfil.frecuencias.indices.map { filtro(banda: $0, Bandas(), fs: fs) }
    }

    /// Devuelve la señal sin y con ecualizador.
    mutating func pasar(_ x: Float, extra: Float) -> (Float, Float) {
        let filtrado = realce.pasar(corte2.pasar(corte1.pasar(x))) + extra
        var ecualizado = filtrado
        for i in bandas.indices { ecualizado = bandas[i].pasar(ecualizado) }
        return (filtrado, ecualizado)
    }
}
