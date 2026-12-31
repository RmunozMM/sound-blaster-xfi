# Driver mínimo (1.6): plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (o superpowers:subagent-driven-development), tarea por tarea.

**Goal:** Una salida «XFi Sonido» con volumen nativo; la app procesa lo que va a ella y lo manda a la X-Fi.

**Architecture:** Un AudioServerPlugIn que solo presenta un dispositivo de salida y descarta el audio. La app lo captura con un *tap* por dispositivo, lee su volumen y decide las salidas del Mac.

**Tech Stack:** C++17 + libASPL v3.1.2 (MIT); Swift 6 (modo v5), SwiftPM, swift-testing; Core Audio. Sin `cmake`: compilar con `clang++`.

**Spec:** `docs/superpowers/specs/2026-12-31-driver-minimo-design.md`

## Global Constraints
- Nombre «XFi Sonido»; UID `cl.rmunoz.xfisonido.salida`; bundle `cl.rmunoz.xfisonido.driver`; estéreo, solo 48000 Hz.
- Firma «Apple Development»; instalar en `/Library/Audio/Plug-Ins/HAL` y reiniciar `coreaudiod` lo hace el usuario con su clave.
- No tocar `ZoomAudioDevice.driver` ni `ParrotAudioPlugin.driver`.
- Sin punto naranja de micrófono ni permisos nuevos. El procesado (XFiDSP `Cadena`) no cambia.
- Antes de cerrar o relanzar la app: `pmset -g assertions | grep 'Playing audio'` vacío.

## Review Focus
1. Suspender y despertar: sigue sonando procesado, nunca a tope.
2. Desenchufar y reenchufar el USB con música: parlantes del Mac y luego vuelta a «XFi Sonido».
3. `coreaudiod` se reinicia con la app abierta: la app vuelve a capturar sola.
4. Elegir AirPods: la app no insiste en recuperar la salida y los avisos se oyen.
5. Cierre forzado: silencio, y al reabrir vuelve a sonar.

## Task 0: cerrar la 1.5 (PR 5)
- [ ] `swift test` (40 pasan), commit de la rama `seguridad-volumen`, `docs/` en un commit aparte, PR a `main`. Fusionar solo si el usuario lo pide.
- [ ] Rama `driver-minimo` desde ahí.

## Task 1: prueba desechable (decide si se sigue)
**Files:** Create `spike/` (no se confirma en git): `Driver.cpp`, `Info.plist`, `construir.sh`, `probar.swift`.
- [ ] Descargar libASPL v3.1.2 a `spike/libASPL` (pedir permiso al descargar). Partir de `examples/NetcatDevice`: `AddStreamWithControlsAsync(aspl::Direction::Output)`, fábrica registrada bajo el tipo `443ABAB8-E7B3-491A-B985-BEB9187030DB`.
- [ ] Compilar y firmar `XFiSonido.driver`; el usuario lo instala.
- [ ] Comprobar, con perilla de parlantes baja: (1) aparece, se elige y las teclas mueven su barra; (2) `CATapDescription(excludingProcesses:[propio], deviceUID: uid, stream: 0)` entrega muestras distintas de cero; no aparece punto naranja ni petición de permiso; (3) el pico capturado de un tono es igual al 100 % y al 25 % de volumen; (4) sin el programa hay silencio; (5) al desinstalar, el dispositivo desaparece.
- [ ] Anotar resultados en el spec. Si falla 1, 2 o 4: **parar y consultar**. Si falla 3: la app no aplica v² (avisar y ajustar Task 4).

## Task 2: driver definitivo
**Files:** Create `driver/Driver.cpp`, `driver/Info.plist`, `driver/construir.sh`, `driver/instalar.sh`, `driver/desinstalar.sh`; libASPL como submódulo en `driver/libASPL` (v3.1.2). Modify `.gitignore`.
**Produces:** `driver/build/XFiSonido.driver`.
- [ ] `construir.sh` compila, firma y termina con `codesign --verify` sin errores.
- [ ] `instalar.sh` / `desinstalar.sh` (piden `sudo`, reinician `coreaudiod`, tocan solo `XFiSonido.driver`).
- [ ] Verificar: `system_profiler SPAudioDataType` muestra «XFi Sonido», 2 canales, 48000. Commit.

## Task 3: decisión de salidas (lógica pura)
**Files:** Create `Sources/XFiDSP/Salidas.swift`, `Tests/XFiDSPTests/SalidasTests.swift`.
**Produces:**
```swift
public enum Salida { case virtual, xfi, otra }
public enum Destino { case virtual, parlantesDelMac, salidaPrincipal }
public enum Evento { case arranque, encendido, reconexion, cambioDeSalida, desconexion, apagado }
public struct Situacion { habilitada: Bool; salida: Salida; avisos: Salida; xfiConectada: Bool; driverInstalado: Bool; ultimaFueXFi: Bool }
public struct Cambio: Equatable { salida: Destino?; avisos: Destino? }
public func decidirSalida(_ evento: Evento, _ s: Situacion) -> Cambio
```
- [ ] Pruebas (base: habilitada, X-Fi conectada, driver instalado, avisos `.otra`), cada una comprobando el `Cambio` completo:

| Prueba | Evento y situación | salida | avisos |
|---|---|---|---|
| alElegirLaXFiPasaALaVirtual | cambioDeSalida, salida `.xfi` | `.virtual` | nil |
| respetaOtraSalidaElegida | arranque, `.otra`, ultimaFueXFi false | nil | nil |
| recuperaSiLaUltimaFueLaXFi | arranque y reconexion, `.otra`, true | `.virtual` | nil |
| alEncenderEligeLaVirtual | encendido, `.otra`, false | `.virtual` | nil |
| losAvisosNoQuedanEnLaXFi | cambioDeSalida, `.virtual`, avisos `.xfi` | nil | `.virtual` |
| losAvisosSiguenALaPrincipal | cambioDeSalida, `.otra`, avisos `.virtual` | nil | `.salidaPrincipal` |
| alDesconectarVaALosParlantes | desconexion, `.virtual`, avisos `.virtual` | `.parlantesDelMac` | `.salidaPrincipal` |
| alApagarVaALosParlantes | apagado, `.virtual` | `.parlantesDelMac` | nil |
| apagadaNoCambiaNada | cambioDeSalida, habilitada false, `.xfi` | nil | nil |
| sinDriverNoCambiaNada | arranque, driverInstalado false, `.xfi` | nil | nil |

- [ ] Verlas fallar, implementar, `swift test`, commit.

## Task 4: capturar la salida virtual y usar su volumen
**Files:** Modify `Motor.swift`, `CoreAudioUtil.swift`, `App.swift`; delete `TeclasVolumen.swift`, `Indicador` se conserva; `XFiDSP/Teclas.swift` queda solo con `Tecla`.
**Consumes:** `Salida`, `decidirSalida` (Task 3).
**Produces:** `buscarSalidaVirtual() -> AudioObjectID?` (por UID); `fijarSalida(_:AudioObjectID)`, `fijarSalidaDeAvisos(_:AudioObjectID)`; `volumen(de:) -> (volumen: Float, silencio: Bool)`; `fijarVolumen(_:silencio:en:)`.
- [ ] Prueba `VolumenPropio` adaptada: `pulsar(.subir, paso: 1/32)` sobre 0.5 da 0.53125 (la usa la perilla). Se borran las pruebas de `leerTecla`.
- [ ] `Motor`: *tap* con `excludingProcesses:deviceUID:stream:`; el agregado pasa a llamarse «XFi Sonido (interno)»; arranque en silencio igual que la 1.5.
- [ ] `Modelo`: activo si habilitada, X-Fi conectada y salida = virtual; ganancia = `ganancia(volumenMac:silencio:nivelMaximo:)` con el volumen del virtual; la perilla escribe ese volumen y muestra el indicador; la primera vez copia el `volumen` guardado.
- [ ] `Modelo` aplica `decidirSalida` en cada evento; guarda `ultimaFueXFi` solo ante cambios que no hizo la app. Parlantes del Mac = salida con transporte integrado.
- [ ] Si la captura o el agregado mueren (reinicio de `coreaudiod`, despertar): recrear el motor.
- [ ] Se quitan el aviso de la 1.5 y los textos de Accesibilidad. `swift test`, commit.

## Task 5: versión 1.6 y comprobación
**Files:** Modify `Configuracion.swift`, `App.swift`, `README.md`, `crear-app.sh`.
- [ ] Sin driver, el panel dice «Falta instalar el driver: ejecuta driver/instalar.sh».
- [ ] Configuración recomienda activar «Abrir al iniciar sesión». README: instalar, desinstalar, límite conocido del spec.
- [ ] Versión 1.6, instalar, y recorrer a mano los cinco puntos de Review Focus, reinicio del Mac y comparación de oído con la 1.5. Commit y PR 6.
