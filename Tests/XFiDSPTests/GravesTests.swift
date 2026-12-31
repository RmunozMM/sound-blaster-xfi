import Foundation
import Testing
@testable import XFiDSP

private func cambio(_ hz: Double) -> Double {
    let sin = amplitud(pasar(hz) { $0.graves = 0 }, en: hz)
    let con = amplitud(pasar(hz) { $0.graves = 1 }, en: hz)
    return 20 * log10(con / sin)
}

@Test(arguments: [90.0, 120])
func elPotenciadorRealzaDondeLosParlantesSuenan(hz: Double) {
    #expect(cambio(hz) > 6)
}

@Test func elPotenciadorNoTocaLasVoces() {
    #expect(abs(cambio(1000)) < 0.5)
}

@Test func losArmonicosDeUnGraveProfundoSeOyen() {
    let a = amplitud(pasar(50) { $0.graves = 1; $0.ecualizador = false }, en: 100)
    #expect(a > 0.06)
}
