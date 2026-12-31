import Testing
@testable import XFiDSP

@Test func procesaSoloConLaXFiComoSalida() {
    #expect(debeProcesar(habilitada: true, xfiEsLaSalida: true))
}

@Test func conOtraSalidaSueltaElAudio() {
    #expect(!debeProcesar(habilitada: true, xfiEsLaSalida: false))
}

@Test func apagadaNoProcesaAunqueLaXFiSeaLaSalida() {
    #expect(!debeProcesar(habilitada: false, xfiEsLaSalida: true))
}
