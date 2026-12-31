import Foundation
import Testing
@testable import XFiDSP

private func ganancias(_ banda: Int, _ db: Float) -> Bandas {
    var b = Bandas()
    b[banda] = db
    return b
}

private let banda840 = 3

@Test func subirUnaBandaRealzaSuFrecuencia() {
    let a = amplitud(pasar(840) { $0.graves = 0; $0.bandas = ganancias(banda840, 12) }, en: 840)
    #expect(abs(a - 0.398) < 0.02)
}

@Test func bajarUnaBandaAtenuaSuFrecuencia() {
    let a = amplitud(pasar(840) { $0.graves = 0; $0.bandas = ganancias(banda840, -12) }, en: 840)
    #expect(abs(a - 0.025) < 0.003)
}

@Test func unaBandaCasiNoTocaLasLejanas() {
    let a = amplitud(pasar(8000) { $0.graves = 0; $0.bandas = ganancias(banda840, 12) }, en: 8000)
    #expect(abs(a - 0.1) < 0.008)
}

@Test func elPerfilPlanoNoColoreaElSonido() {
    let a = amplitud(pasar(840) { $0.graves = 0; $0.bandas = Perfil.plano.bandas }, en: 840)
    #expect(abs(a - 0.1) < 0.002)
}

@Test func moverUnaBandaConLaMusicaSonandoTieneEfecto() {
    var cadena = Cadena(frecuenciaMuestreo: fs)
    cadena.ajustes.graves = 0
    cadena.ajustes.bandas = Perfil.plano.bandas
    var salida: [Float] = []
    for n in 0..<96_000 {
        if n == 24_000 { cadena.ajustes.bandas = ganancias(banda840, 12) }
        let x = 0.1 * Float(sin(2 * .pi * 840 * Double(n) / fs))
        let y = cadena.procesar(izquierda: x, derecha: x).0
        if n >= 48_000 { salida.append(y) }
    }
    #expect(abs(amplitud(salida, en: 840) - 0.398) < 0.02)
}

@Test func laCurvaDibujadaCoincideConElFiltro() {
    #expect(abs(curva(ganancias(banda840, 12), en: 840, fs: fs) - 12) < 0.1)
    #expect(abs(curva(Bandas(), en: 500, fs: fs)) < 0.001)
}

@Test func usaLasBandasDelEcualizadorDolbyAtmosDeSony() {
    #expect(Perfil.frecuencias == [47, 230, 470, 840, 1300, 2300, 3800, 5800, 9000, 14000])
}

@Test func laBandaDe230AlcanzaLosGravesQueSiSuenan() {
    var b = Bandas()
    b[1] = 6
    #expect(curva(b, en: 125, fs: fs) > 2)
}

@Test func edifierSuaveEsElMismoSinRealceDeAgudos() {
    let base = Perfil.edifier.bandas, suave = Perfil.edifierSuave.bandas
    for i in 0..<7 { #expect(suave[i] == base[i]) }
    for i in 7..<10 { #expect(suave[i] == 0) }
    #expect(Perfil.edifierSuave.rawValue == "Edifier suave")
}
