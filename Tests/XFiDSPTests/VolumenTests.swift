import Testing
@testable import XFiDSP

@Test func elVolumenDelMacSeAplicaSobreElNivelMaximo() {
    #expect(ganancia(volumenMac: 1, silencio: false, nivelMaximo: 0.5) == 0.5)
    #expect(ganancia(volumenMac: 0.5, silencio: false, nivelMaximo: 0.8) == 0.2)
    #expect(ganancia(volumenMac: 0, silencio: false, nivelMaximo: 1) == 0)
}

@Test func silenciarEnElMacSilencia() {
    #expect(ganancia(volumenMac: 1, silencio: true, nivelMaximo: 1) == 0)
}

@Test func sinVolumenEnElMacMandaElNivelMaximo() {
    #expect(ganancia(volumenMac: nil, silencio: false, nivelMaximo: 0.3) == 0.3)
}
