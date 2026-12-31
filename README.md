# XFi Sonido

App de barra de menú que toma el sonido del Mac, lo mejora y lo envía a una
Sound Blaster X-Fi Surround 5.1 USB, pensada para unos Edifier R1000T4.

    ./crear-app.sh instalar
    open "/Applications/XFi Sonido.app"

## Uso

Al abrirla aparece una ventana con el arranque al iniciar sesión y los permisos;
el sonido se ajusta desde el ícono de la barra de menú. Si ya está en marcha, abrirla otra vez trae esa ventana.

Si al abrirla la X-Fi es la salida elegida en el Mac, se activa sola.

1. Cable de 3,5 mm a RCA: salida frontal de la X-Fi a una entrada de los parlantes.
2. Perillas de graves y agudos al centro y volumen de los parlantes bajo.
3. Ícono del parlante en la barra de menú → "Enviar el sonido a la X-Fi".
4. La primera vez macOS pide permiso para capturar el audio del sistema.

La app actúa solo mientras la X-Fi es la salida elegida en el Mac. Si eliges
otra (AirPods, monitor), suelta el audio y suena por ahí; al volver a la X-Fi,
lo retoma.

Teclas de volumen: la X-Fi no tiene control propio, así que la app se queda con
las teclas y lleva su volumen; para eso pide permiso de Accesibilidad.
"Nivel máximo" es el tope en ambos casos.

Ojo: con la X-Fi como salida, al salir de la app el sonido queda al máximo de
la tarjeta. Por eso avisa antes de apagarse o salir; baja primero la perilla de
los parlantes. El aviso no cubre un cierre forzado.

La perilla de la X-Fi también sube, baja y silencia ese volumen propio (la app
la lee con el mismo pedido USB que usa Linux). Solo funciona con la app activa.

Al apagar el interruptor o salir, el Mac vuelve a sonar como antes.

## Ecualizador

Diez bandas de ±12 dB (las del ecualizador Dolby Atmos de Sony), que se arrastran sobre la curva y se oyen al instante.
Perfiles: Plano, Edifier, Voz, Graves y Noche. Lo que se ajuste queda guardado
(al elegir un perfil se reemplaza).

"Restablecer predeterminado" vuelve a la mejora activada, perfil Edifier y
potenciador de graves a la mitad. No cambia el volumen ni el nivel máximo.

## Pendiente

- Los perfiles del ecualizador están puestos a ojo; falta medir los parlantes.
- La comparación con y sin mejora no iguala el volumen percibido.
