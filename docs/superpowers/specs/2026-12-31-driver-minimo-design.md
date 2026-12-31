# XFi Sonido: driver mínimo (versión 1.6)

## Intención
Que el Mac trate la salida como una tarjeta normal (barra de volumen y teclas
nativas) y que, si la app se cierra con la salida en «XFi Sonido», el resultado
sea silencio y no la X-Fi a tope. El sonido que ya gusta no cambia.

## Objetivos
- Salida «XFi Sonido» visible en el Mac, con volumen y silencio.
- El mismo procesado de la 1.5 (curva, graves, limitador) hacia la X-Fi.
- Teclas de volumen sin permiso de Accesibilidad.
- La perilla de la X-Fi mueve la barra de volumen del Mac.
- Se instala y desinstala con un script cada uno.

## No objetivos
5.1, firmware, DriverKit, micrófono, notarizar o repartir a terceros, mezclador
por app, medición de parlantes.

## Fracaso aunque «funcione»
Que el Mac quede sin audio por el driver; que suene a tope al cerrar la app;
punto naranja de micrófono (el indicador de grabación del audio del sistema que
macOS ya muestre hoy es aceptable); que la curva suene distinta.

## Restricciones
macOS 27.3, Apple Silicon, certificado Apple Development. Instalar en
`/Library/Audio/Plug-Ins/HAL` pide clave de administrador (la escribe el
usuario) y reiniciar `coreaudiod`. No tocar los drivers de Zoom ni Parrot.

## Enfoques considerados
1. **Driver mínimo (elegido).** Solo presenta la salida con volumen y silencio;
   la app captura lo que va a ella. Poco código en `coreaudiod` y reusa la app.
   Riesgo: falta comprobar que la captura sirva sobre una salida virtual.
2. Driver con retorno de audio (como BlackHole). Probado, pero pide permiso de
   micrófono y probablemente muestre el punto naranja.
3. Todo dentro del driver. No necesita la app, pero es mucho más frágil.

El usuario eligió el 1.

## Paso 0: prueba desechable (decide si se sigue)
Instalar un driver mínimo y comprobar:
1. El Mac lo muestra, lo acepta como salida y las teclas mueven su barra.
2. Un *tap* con `initExcludingProcesses:andDeviceUID:withStream:` sobre él
   recibe el audio, sin punto naranja y sin permisos nuevos.
3. La señal capturada llega **antes** del volumen del dispositivo (si ya viene
   atenuada, la app no debe atenuar otra vez).
4. Cerrando el programa de prueba hay silencio.
5. Desinstalar deja el Mac como estaba.

Si falla 1, 2 o 4: parar y consultar antes de pasar al enfoque 2.

## Cómo queda
**Driver** (base libASPL, licencia MIT; Mac sin `cmake` instalado):
dispositivo de salida estéreo, nombre «XFi Sonido», UID
`cl.rmunoz.xfisonido.salida`, solo 48 kHz, volumen y silencio. Descarta el
audio; no lo transforma ni guarda.

**App:**
- Captura solo lo que va a «XFi Sonido» y lo procesa hacia la X-Fi. El
  dispositivo privado combinado deja de llamarse «XFi Sonido».
- Lee volumen y silencio del dispositivo virtual y aplica la misma fórmula de
  hoy (v² × nivel máximo).
- La perilla escribe ese volumen; se mantiene el indicador en pantalla.
- Se quitan las teclas interceptadas y el volumen propio. La primera vez, el
  volumen virtual toma el que la app tenía guardado.
- «Abrir al iniciar sesión» pasa a ser necesario: sin app no hay sonido por
  esta salida.

## Decisiones propuestas (cambiables)
| Situación | Qué pasa |
|---|---|
| Se elige la X-Fi directa, o macOS la elige al enchufarla, con la app encendida | La app cambia a «XFi Sonido» |
| Los avisos del sistema apuntan a la X-Fi | La app los cambia a «XFi Sonido», para que no suenen a tope |
| Se desconecta la X-Fi estando en «XFi Sonido» | Cambia a los parlantes del Mac y lo dice en el panel |
| Se abre la app, se enciende el interruptor o vuelve la X-Fi | Elige «XFi Sonido» si al encender el interruptor, o si la última salida usada fue esa o la X-Fi; si antes se eligió otra, la respeta |
| Interruptor apagado | La app no cambia salidas |
| Los avisos quedaron en «XFi Sonido» y la salida principal ya no lo es | Los avisos pasan a la salida principal |
| Apagado o cierre de sesión del Mac | No cambia la salida |
| Se apaga el interruptor o se sale desde el panel | Cambia a los parlantes del Mac (ya no hace falta el aviso de la 1.5) |
| La app se cierra a la fuerza o falla la captura | Silencio; el panel explica el fallo si la app sigue viva |
| Se eligen AirPods u otra salida | La app no hace nada, como hoy |
| El driver no está instalado | La app lo dice y ofrece las instrucciones; no hay modo antiguo |

Para volver atrás: desinstalar el driver y reinstalar la 1.5 (debe estar en su
propio PR antes de empezar).

## Límite conocido
La X-Fi sigue sonando sin control si una app la elige directamente, o si macOS
la deja como salida cuando XFi Sonido no está abierta (al arrancar antes de que
se inicie, o al reenchufarla con la app cerrada).

## Cómo se comprueba
- Pruebas unitarias de las decisiones de la tabla (lógica pura en XFiDSP) y las
  40 actuales.
- A mano, con la perilla de los parlantes baja: cerrar a la fuerza, suspender y
  despertar, desconectar y reconectar el USB, reiniciar el Mac, avisos del
  sistema, AirPods, teclas y perilla.
- Comparar de oído con la 1.5 con el mismo nivel.

## Queda para quien construya
Cómo compilar el driver y libASPL, estructura de carpetas, scripts, y cómo se
escuchan los cambios de volumen.

## Resultado del paso 0 (31-12-2026)
- El Mac muestra «XFi Sonido» (virtual, 48 kHz) con control de volumen.
- El *tap* por dispositivo recibe el audio, sin pedir permisos nuevos.
- La señal llega antes del volumen (igual a 100 %, 25 % y 0 %): la app aplica v².
- El primer sonido tras cambiar la salida se perdió entero (2 s) en las 4 series;
  los siguientes llegaron completos, también tras 12 s en silencio. No depende
  de `TapAutoStart`. Hay que revisarlo en la app (tarea 4).
- Pendiente a mano: teclas, punto de color y silencio sin la app.
