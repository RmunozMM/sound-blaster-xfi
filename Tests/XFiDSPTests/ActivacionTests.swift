import Testing
@testable import XFiDSP

@Test func seActivaCuandoLaXFiEsLaSalida() {
    #expect(debeActivarse(activa: false, apagadaAMano: false, xfiEsLaSalida: true))
}

@Test func noSeActivaSiYaEstaActivaOLaSalidaEsOtra() {
    #expect(!debeActivarse(activa: true, apagadaAMano: false, xfiEsLaSalida: true))
    #expect(!debeActivarse(activa: false, apagadaAMano: false, xfiEsLaSalida: false))
}

@Test func respetaCuandoSeApagoAMano() {
    #expect(!debeActivarse(activa: false, apagadaAMano: true, xfiEsLaSalida: true))
}
