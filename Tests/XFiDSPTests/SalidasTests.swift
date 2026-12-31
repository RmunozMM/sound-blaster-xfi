import Testing
@testable import XFiDSP

private func situacion(_ salida: Salida, avisos: Salida = .otra, habilitada: Bool = true,
                       driver: Bool = true, ultima: Bool = false) -> Situacion {
    Situacion(habilitada: habilitada, salida: salida, avisos: avisos, xfiConectada: true,
              driverInstalado: driver, ultimaFueXFi: ultima)
}

@Test func alElegirLaXFiPasaALaVirtual() {
    #expect(decidirSalida(.cambioDeSalida, situacion(.xfi)) == Cambio(salida: .virtual))
}

@Test func respetaOtraSalidaElegida() {
    #expect(decidirSalida(.arranque, situacion(.otra)) == Cambio())
}

@Test func recuperaSiLaUltimaFueLaXFi() {
    #expect(decidirSalida(.arranque, situacion(.otra, ultima: true)) == Cambio(salida: .virtual))
    #expect(decidirSalida(.reconexion, situacion(.otra, ultima: true)) == Cambio(salida: .virtual))
}

@Test func alEncenderEligeLaVirtual() {
    #expect(decidirSalida(.encendido, situacion(.otra)) == Cambio(salida: .virtual))
}

@Test func losAvisosNoQuedanEnLaXFi() {
    #expect(decidirSalida(.cambioDeSalida, situacion(.virtual, avisos: .xfi)) == Cambio(avisos: .virtual))
    #expect(decidirSalida(.cambioDeSalida, situacion(.xfi, avisos: .xfi)) == Cambio(salida: .virtual, avisos: .virtual))
}

@Test func losAvisosSiguenALaPrincipal() {
    #expect(decidirSalida(.cambioDeSalida, situacion(.otra, avisos: .virtual)) == Cambio(avisos: .salidaPrincipal))
}

@Test func alDesconectarVaALosParlantes() {
    #expect(decidirSalida(.desconexion, situacion(.virtual, avisos: .virtual))
            == Cambio(salida: .parlantesDelMac, avisos: .salidaPrincipal))
}

@Test func alApagarVaALosParlantes() {
    #expect(decidirSalida(.apagado, situacion(.virtual)) == Cambio(salida: .parlantesDelMac))
}

@Test func apagadaNoCambiaNada() {
    #expect(decidirSalida(.cambioDeSalida, situacion(.xfi, avisos: .xfi, habilitada: false)) == Cambio())
}

@Test func sinDriverNoCambiaNada() {
    #expect(decidirSalida(.arranque, situacion(.xfi, driver: false)) == Cambio())
}

@Test func sinLaXFiNoSeQuedaEnXFiSonido() {
    var s = situacion(.virtual)
    s.xfiConectada = false
    #expect(decidirSalida(.arranque, s) == Cambio(salida: .parlantesDelMac))
    #expect(decidirSalida(.cambioDeSalida, s) == Cambio(salida: .parlantesDelMac))
}

@Test func conOtraSalidaLosAvisosTampocoQuedanEnLaXFi() {
    #expect(decidirSalida(.cambioDeSalida, situacion(.otra, avisos: .xfi)) == Cambio(avisos: .salidaPrincipal))
}

@Test func loElegidoConLaAppCerradaSeRespeta() {
    #expect(!ultimaTrasAbrir(previa: true, salida: .otra, cambioConLaAppCerrada: true))
    #expect(ultimaTrasAbrir(previa: true, salida: .otra, cambioConLaAppCerrada: false))
    #expect(ultimaTrasAbrir(previa: false, salida: .virtual, cambioConLaAppCerrada: true))
}
