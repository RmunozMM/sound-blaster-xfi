import Testing
@testable import XFiDSP

@Test func subirYBajarAvanzanDeADieciseisavos() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.subir)
    #expect(v.nivel == 0.5625)
    v.pulsar(.bajar)
    v.pulsar(.bajar)
    #expect(v.nivel == 0.4375)
}

@Test func elVolumenNoSaleDelRango() {
    var v = VolumenPropio(nivel: 1)
    v.pulsar(.subir)
    #expect(v.nivel == 1)
    v.nivel = 0
    v.pulsar(.bajar)
    #expect(v.nivel == 0)
}

@Test func silenciarAlternaYSubirLoQuita() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.silencio)
    #expect(v.silencio)
    v.pulsar(.silencio)
    #expect(!v.silencio)
    v.pulsar(.silencio)
    v.pulsar(.subir)
    #expect(!v.silencio)
}

@Test func laPerillaAvanzaDeATreintaidosavos() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.subir, paso: 1 / 32)
    #expect(v.nivel == 0.53125)
}
