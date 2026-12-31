/// La app mueve audio solo mientras el Mac apunta a XFi Sonido. Con cualquier otra
/// salida (AirPods, monitor) no captura nada.
public func debeProcesar(habilitada: Bool, salidaEsLaVirtual: Bool) -> Bool {
    habilitada && salidaEsLaVirtual
}
