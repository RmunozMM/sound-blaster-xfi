/// La app toma el audio solo mientras la X-Fi es la salida elegida en el Mac.
/// Con cualquier otra (AirPods, monitor) lo suelta, para que suene ahí.
public func debeProcesar(habilitada: Bool, xfiEsLaSalida: Bool) -> Bool {
    habilitada && xfiEsLaSalida
}
