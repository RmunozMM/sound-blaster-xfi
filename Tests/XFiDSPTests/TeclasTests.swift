import Testing
@testable import XFiDSP

/// data1 de un evento de tecla multimedia: código arriba, estado (0x0A = abajo) en el segundo byte.
func data1(_ codigo: Int, _ estado: Int) -> Int { codigo << 16 | estado << 8 }

@Test func reconoceLasTresTeclasDeVolumen() {
    #expect(leerTecla(data1: data1(0, 0x0A))?.tecla == .subir)
    #expect(leerTecla(data1: data1(1, 0x0A))?.tecla == .bajar)
    #expect(leerTecla(data1: data1(7, 0x0A))?.tecla == .silencio)
}

@Test func distinguePresionarDeSoltar() {
    #expect(leerTecla(data1: data1(0, 0x0A))?.presionada == true)
    #expect(leerTecla(data1: data1(0, 0x0B))?.presionada == false)
}

@Test func ignoraOtrasTeclasMultimedia() {
    #expect(leerTecla(data1: data1(16, 0x0A)) == nil)   // reproducir/pausa
}

@Test func subirYBajarAvanzanDeADieciseisavos() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.subir)
    #expect(v.nivel == 0.5625)
    v.pulsar(.bajar)
    v.pulsar(.bajar)
    #expect(v.nivel == 0.4375)
}

@Test func elVolumenNoSaleDelRango() {
    var v = VolumenPropio(nivel: 1)
    v.pulsar(.subir)
    #expect(v.nivel == 1)
    v.nivel = 0
    v.pulsar(.bajar)
    #expect(v.nivel == 0)
}

@Test func silenciarAlternaYSubirLoQuita() {
    var v = VolumenPropio(nivel: 0.5)
    v.pulsar(.silencio)
    #expect(v.silencio)
    v.pulsar(.silencio)
    #expect(!v.silencio)
    v.pulsar(.silencio)
    v.pulsar(.subir)
    #expect(!v.silencio)
}
