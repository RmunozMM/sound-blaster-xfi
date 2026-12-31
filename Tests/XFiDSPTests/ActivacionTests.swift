import Testing
@testable import XFiDSP

@Test func procesaSoloConLaXFiComoSalida() {
    #expect(debeProcesar(habilitada: true, salidaEsLaVirtual: true))
}

@Test func conOtraSalidaSueltaElAudio() {
    #expect(!debeProcesar(habilitada: true, salidaEsLaVirtual: false))
}

@Test func apagadaNoProcesaAunqueLaXFiSeaLaSalida() {
    #expect(!debeProcesar(habilitada: false, salidaEsLaVirtual: true))
}
