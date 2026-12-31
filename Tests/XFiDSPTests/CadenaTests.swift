import Foundation
import Testing
@testable import XFiDSP

let fs = 48_000.0

/// Pasa un tono por la cadena y devuelve la salida izquierda, sin el primer segundo.
func pasar(_ hz: Double, amplitud: Float = 0.1, _ ajustar: (inout Ajustes) -> Void = { _ in }) -> [Float] {
    var cadena = Cadena(frecuenciaMuestreo: fs)
    ajustar(&cadena.ajustes)
    var salida: [Float] = []
    for n in 0..<96_000 {
        let x = amplitud * Float(sin(2 * .pi * hz * Double(n) / fs))
        let y = cadena.procesar(izquierda: x, derecha: x).0
        if n >= 48_000 { salida.append(y) }
    }
    return salida
}

/// Amplitud de una sola frecuencia en la señal.
func amplitud(_ señal: [Float], en hz: Double) -> Double {
    var s = 0.0, c = 0.0
    for (n, v) in señal.enumerated() {
        let fase = 2 * .pi * hz * Double(n) / fs
        s += Double(v) * sin(fase)
        c += Double(v) * cos(fase)
    }
    return 2 * (s * s + c * c).squareRoot() / Double(señal.count)
}

@Test func volumenCeroEsSilencio() {
    #expect(pasar(1000) { $0.volumen = 0 }.allSatisfy { $0 == 0 })
}

@Test func elVolumenEscalaLaSalida() {
    let a = amplitud(pasar(1000) { $0.procesar = false; $0.volumen = 0.5 }, en: 1000)
    #expect(abs(a - 0.05) < 0.001)
}

@Test func sinProcesoElSonidoPasaIgual() {
    let a = amplitud(pasar(40) { $0.procesar = false }, en: 40)
    #expect(abs(a - 0.1) < 0.001)
}

@Test func recortaLoQueElParlanteNoPuedeReproducir() {
    let a = amplitud(pasar(30) { $0.graves = 0 }, en: 30)
    #expect(a < 0.025)   // al menos 12 dB menos
}

@Test func losGravesVirtualesCreanArmonicos() {
    let con = amplitud(pasar(50) { $0.graves = 1; $0.ecualizador = false }, en: 100)
    let sin = amplitud(pasar(50) { $0.graves = 0; $0.ecualizador = false }, en: 100)
    #expect(con > 0.005)
    #expect(sin < 0.001)
}

@Test func losGravesVirtualesNoTocanLosMedios() {
    let a = amplitud(pasar(1000) { $0.graves = 1; $0.ecualizador = false }, en: 1000)
    #expect(abs(a - 0.1) < 0.005)
}

@Test func elEcualizadorSoloActuaSiEstaActivo() {
    let con = amplitud(pasar(10_000) { $0.graves = 0 }, en: 10_000)
    let sin = amplitud(pasar(10_000) { $0.graves = 0; $0.ecualizador = false }, en: 10_000)
    #expect(con > sin * 1.1)
}

@Test(arguments: [50.0, 120, 1000, 8000])
func nuncaSaturaLaSalida(hz: Double) {
    let salida = pasar(hz, amplitud: 1) { $0.graves = 1 }
    #expect(salida.allSatisfy { abs($0) <= 0.981 })
}

@Test func unaMuestraInvalidaNoDejaLaCadenaMuda() {
    var cadena = Cadena(frecuenciaMuestreo: fs)
    _ = cadena.procesar(izquierda: .nan, derecha: .infinity)
    var pico: Float = 0
    for n in 0..<4800 {
        let x = 0.1 * Float(sin(2 * .pi * 1000 * Double(n) / fs))
        let y = cadena.procesar(izquierda: x, derecha: x)
        #expect(y.0.isFinite && y.1.isFinite)
        pico = max(pico, abs(y.0))
    }
    #expect(pico > 0.05)
}
