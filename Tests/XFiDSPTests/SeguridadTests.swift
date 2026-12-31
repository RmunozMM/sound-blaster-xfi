import Testing
@testable import XFiDSP

@Test func elMotorArrancaEnSilencio() {
    var cadena = Cadena(frecuenciaMuestreo: 48_000)
    cadena.ajustes = .deArranque
    let (l, r) = cadena.procesar(izquierda: 0.8, derecha: -0.8)
    #expect(l == 0 && r == 0)
}

@Test func avisaSoloSiLaXFiQuedariaSonandoDirecto() {
    #expect(debeAvisarAntesDeSoltar(activo: true, xfiEsLaSalida: true))
    #expect(!debeAvisarAntesDeSoltar(activo: false, xfiEsLaSalida: true))
    #expect(!debeAvisarAntesDeSoltar(activo: true, xfiEsLaSalida: false))
}
