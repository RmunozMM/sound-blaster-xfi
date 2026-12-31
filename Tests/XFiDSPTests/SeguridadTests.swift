import Testing
@testable import XFiDSP

@Test func elMotorArrancaEnSilencio() {
    var cadena = Cadena(frecuenciaMuestreo: 48_000)
    cadena.ajustes = .deArranque
    let (l, r) = cadena.procesar(izquierda: 0.8, derecha: -0.8)
    #expect(l == 0 && r == 0)
}

