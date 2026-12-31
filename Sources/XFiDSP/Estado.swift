/// Lo que se muestra bajo el interruptor mientras la app está activa.
public func mensajeDeEstado(segundosSinSenal: Double, otrosReproducen: Bool) -> String {
    if segundosSinSenal < 5 { return "Sonando por la X-Fi" }
    // El silencio solo es sospechoso si alguna app dice estar reproduciendo.
    return otrosReproducen
        ? "Sin señal. Si algo está sonando, revisa el permiso de grabación de audio del sistema."
        : "Listo: no hay nada sonando"
}
