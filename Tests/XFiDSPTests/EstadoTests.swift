import Testing
@testable import XFiDSP

@Test func conSenalRecienteDiceQueSuena() {
    #expect(mensajeDeEstado(segundosSinSenal: 1, otrosReproducen: false) == "Sonando por la X-Fi")
}

@Test func enSilencioNoAsustaConElPermiso() {
    #expect(mensajeDeEstado(segundosSinSenal: 30, otrosReproducen: false) == "Listo: no hay nada sonando")
}

@Test func avisaDelPermisoSoloSiAlgoSuenaYNoLlega() {
    #expect(mensajeDeEstado(segundosSinSenal: 30, otrosReproducen: true).contains("permiso"))
}
