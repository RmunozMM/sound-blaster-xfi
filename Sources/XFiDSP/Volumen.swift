/// Ganancia final a partir del volumen que mueven las teclas del Mac.
/// El cuadrado hace que el recorrido se sienta parejo al oído.
/// `volumenMac` es nil cuando la salida elegida no tiene control de volumen.
public func ganancia(volumenMac: Float?, silencio: Bool, nivelMaximo: Float) -> Float {
    if silencio { return 0 }
    guard let v = volumenMac else { return nivelMaximo }
    return v * v * nivelMaximo
}
