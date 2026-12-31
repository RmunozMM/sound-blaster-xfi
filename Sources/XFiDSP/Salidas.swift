/// A qué aparato apunta el Mac.
public enum Salida: Sendable { case virtual, xfi, otra }
public enum Destino: Sendable { case virtual, parlantesDelMac, salidaPrincipal }
public enum Evento: Sendable { case arranque, encendido, reconexion, cambioDeSalida, desconexion, apagado }

public struct Situacion: Sendable {
    public var habilitada: Bool
    public var salida: Salida
    public var avisos: Salida
    public var xfiConectada: Bool
    public var driverInstalado: Bool
    /// Lo último que eligió la persona fue la X-Fi (o XFi Sonido).
    public var ultimaFueXFi: Bool

    public init(habilitada: Bool, salida: Salida, avisos: Salida, xfiConectada: Bool,
                driverInstalado: Bool, ultimaFueXFi: Bool) {
        self.habilitada = habilitada
        self.salida = salida
        self.avisos = avisos
        self.xfiConectada = xfiConectada
        self.driverInstalado = driverInstalado
        self.ultimaFueXFi = ultimaFueXFi
    }
}

public struct Cambio: Equatable, Sendable {
    public var salida: Destino?
    public var avisos: Destino?
    public init(salida: Destino? = nil, avisos: Destino? = nil) {
        self.salida = salida
        self.avisos = avisos
    }
}

/// Qué salidas cambiar. La X-Fi nunca se deja como salida con la app encendida:
/// sin pasar por XFi Sonido sonaría al máximo.
public func decidirSalida(_ evento: Evento, _ s: Situacion) -> Cambio {
    guard s.driverInstalado else { return Cambio() }
    var cambio = Cambio()
    let puedeTomarla = s.habilitada && s.xfiConectada && s.salida != .virtual
    // Sin la tarjeta, XFi Sonido no suena: mejor los parlantes del Mac.
    if s.habilitada && !s.xfiConectada && s.salida == .virtual && evento != .apagado {
        cambio.salida = .parlantesDelMac
    }
    switch evento {
    case .arranque, .reconexion:
        if puedeTomarla && (s.salida == .xfi || s.ultimaFueXFi) { cambio.salida = .virtual }
    case .encendido:
        if puedeTomarla { cambio.salida = .virtual }
    case .cambioDeSalida:
        if puedeTomarla && s.salida == .xfi { cambio.salida = .virtual }
    case .desconexion, .apagado:
        if s.salida == .virtual { cambio.salida = .parlantesDelMac }
    }
    guard s.habilitada || evento == .apagado else { return cambio }
    let quedaEnLaVirtual = cambio.salida == .virtual || (cambio.salida == nil && s.salida == .virtual)
    if quedaEnLaVirtual && s.avisos == .xfi { cambio.avisos = .virtual }
    if !quedaEnLaVirtual && s.avisos != .otra { cambio.avisos = .salidaPrincipal }
    return cambio
}

/// Al abrir: si con la app cerrada se eligió otra salida, se respeta.
public func ultimaTrasAbrir(previa: Bool, salida: Salida, cambioConLaAppCerrada: Bool) -> Bool {
    cambioConLaAppCerrada ? salida != .otra : previa
}
