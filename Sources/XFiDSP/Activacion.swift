/// Si la app debe tomar el audio por su cuenta. Al iniciar sesión la tarjeta
/// puede tardar en aparecer, y sin la app sonaría al máximo.
public func debeActivarse(activa: Bool, apagadaAMano: Bool, xfiEsLaSalida: Bool) -> Bool {
    !activa && !apagadaAMano && xfiEsLaSalida
}
