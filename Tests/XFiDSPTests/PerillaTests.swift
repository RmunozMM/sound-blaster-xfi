import Testing
@testable import XFiDSP

@Test func laPerillaSubeBajaYSilencia() {
    var p = Perilla()
    #expect(p.interpretar(codigo: 0x10, en: 1) == .subir)
    #expect(p.interpretar(codigo: 0x0f, en: 2) == .bajar)
    #expect(p.interpretar(codigo: 0x0d, en: 3) == .silencio)
    #expect(p.interpretar(codigo: 0x42, en: 4) == nil)
}

@Test func unSilencioEnPlenoGiroSeIgnora() {
    var p = Perilla()
    _ = p.interpretar(codigo: 0x0f, en: 10)
    #expect(p.interpretar(codigo: 0x0d, en: 10.05) == nil)
    #expect(p.interpretar(codigo: 0x0d, en: 10.6) == .silencio)
}

@Test func laPerillaAvanzaEnPasosMasFinosQueElTeclado() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.subir, paso: 1 / 32)
    #expect(v.nivel == 0.53125)
}
