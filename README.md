# XFi Sonido

App de barra de menú que toma el sonido del Mac, lo mejora y lo envía a una
Sound Blaster X-Fi Surround 5.1 USB, pensada para unos Edifier R1000T4.

Instalar (la primera vez, clonando con `--recurse-submodules`):

    ./driver/construir.sh
    ./driver/instalar.sh          # pide la clave y reinicia el audio del Mac
    ./crear-app.sh instalar
    open "/Applications/XFi Sonido.app"

Quitar el driver: `./driver/desinstalar.sh`.

## Uso

El driver agrega al Mac la salida **XFi Sonido**, con su barra y sus teclas de
volumen. La app toma lo que va a esa salida, lo mejora y lo envía a la X-Fi.
La primera vez macOS pide permiso para capturar el audio del sistema.

1. Cable de 3,5 mm a RCA: salida frontal de la X-Fi a una entrada de los parlantes.
2. Perillas de graves y agudos al centro y volumen de los parlantes bajo.
3. Elige **XFi Sonido** como salida. Activa «Abrir al iniciar sesión».

Qué hace la app con las salidas mientras está encendida:

- Si eliges la X-Fi directa (o macOS la elige al enchufarla), cambia a XFi Sonido.
- Con AirPods, un monitor u otra salida, no interviene.
- Si desenchufas la X-Fi, apagas el interruptor o sales, pasa a los parlantes del Mac.
- Los avisos del sistema no se dejan apuntando a la X-Fi.

La perilla de la X-Fi sube, baja y silencia la barra de volumen de XFi Sonido
(la app la lee con el mismo pedido USB que usa Linux). "Nivel máximo" es el tope.

Si la app se cierra, XFi Sonido queda en silencio.

**Límite conocido:** la X-Fi sigue sonando al máximo si una app la elige
directamente, o si macOS la deja como salida cuando XFi Sonido no está abierta.

El driver usa [libASPL](https://github.com/gavv/libASPL) (MIT).

## Ecualizador

Diez bandas de ±12 dB (las del ecualizador Dolby Atmos de Sony), que se arrastran sobre la curva y se oyen al instante.
Perfiles: Plano, Edifier, Edifier suave (sin realce de agudos), Voz, Graves y Noche. Lo que se ajuste queda guardado
(al elegir un perfil se reemplaza).

"Restablecer predeterminado" vuelve a la mejora activada, perfil Edifier y
potenciador de graves a la mitad. No cambia el volumen ni el nivel máximo.

## Pendiente

- Los perfiles del ecualizador están puestos a ojo; falta medir los parlantes.
- La comparación con y sin mejora no iguala el volumen percibido.
