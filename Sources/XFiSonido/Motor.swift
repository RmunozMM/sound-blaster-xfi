import CoreAudio
import os
import XFiDSP

/// Toma lo que el Mac envía a «XFi Sonido», lo procesa y lo manda a la X-Fi.
/// Si la app se cierra, ese audio se queda en la salida virtual: hay silencio.
final class Motor {
    struct Estado { var ajustes = Ajustes.deArranque; var pico: Float = 0 }

    let estado = OSAllocatedUnfairLock(initialState: Estado())
    private(set) var xfi = AudioObjectID(0)
    private(set) var virtual = AudioObjectID(0)
    private var captura = AudioObjectID(0)
    private var agregado = AudioObjectID(0)
    private var proceso: AudioDeviceIOProcID?

    /// Crea la captura y el dispositivo combinado, sin empezar a mover audio.
    func preparar() throws {
        guard let tarjeta = buscarXFi(), let uid = leerTexto(tarjeta, kAudioDevicePropertyDeviceUID) else {
            throw ErrorAudio(description: "No encuentro la X-Fi. ¿Está conectada?")
        }
        guard let salida = buscarSalidaVirtual() else {
            throw ErrorAudio(description: "Falta instalar el driver: ejecuta driver/instalar.sh")
        }
        xfi = tarjeta
        virtual = salida

        // Sin excluirnos podríamos capturar nuestra propia salida.
        var dir = direccion(kAudioHardwarePropertyTranslatePIDToProcessObject)
        var pid = getpid()
        var propio = AudioObjectID(kAudioObjectUnknown)
        var tamaño = UInt32(MemoryLayout<AudioObjectID>.size)
        try revisar(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &dir,
                                               UInt32(MemoryLayout<pid_t>.size), &pid, &tamaño, &propio),
                    "Identificar la app")
        guard propio != kAudioObjectUnknown else { throw ErrorAudio(description: "No pude identificar la app") }

        let descripcion = CATapDescription(__excludingProcesses: [NSNumber(value: propio)],
                                           andDeviceUID: uidVirtual, withStream: 0)
        descripcion.name = "XFi Sonido"
        descripcion.isPrivate = true
        descripcion.muteBehavior = .unmuted
        try revisar(AudioHardwareCreateProcessTap(descripcion, &captura), "Capturar el audio del Mac")

        let combinado: [String: Any] = [
            kAudioAggregateDeviceNameKey: "XFi Sonido (interno)",
            kAudioAggregateDeviceUIDKey: "cl.rmunoz.xfisonido.\(UUID().uuidString)",
            kAudioAggregateDeviceMainSubDeviceKey: uid,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: descripcion.uuid.uuidString,
                                               kAudioSubTapDriftCompensationKey: true]],
        ]
        try revisar(AudioHardwareCreateAggregateDevice(combinado as CFDictionary, &agregado),
                    "Crear la salida combinada")

        var frecuencia = Float64(48_000)
        var dirFrecuencia = direccion(kAudioDevicePropertyNominalSampleRate)
        try revisar(AudioObjectSetPropertyData(agregado, &dirFrecuencia, 0, nil,
                                               UInt32(MemoryLayout<Float64>.size), &frecuencia),
                    "Fijar 48 kHz")
    }

    /// Falso si el sistema de audio se reinició o cambió algún aparato bajo el motor.
    var vivo: Bool {
        agregado != 0
            && leer(agregado, kAudioObjectPropertyClass, inicial: AudioClassID(0)) == kAudioAggregateDeviceClassID
            && buscarXFi() == xfi && buscarSalidaVirtual() == virtual
    }

    /// Canales de cada bloque de entrada y de salida del dispositivo combinado.
    func canales(_ ambito: AudioObjectPropertyScope) -> [Int] {
        var dir = direccion(kAudioDevicePropertyStreamConfiguration, ambito)
        var tamaño: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(agregado, &dir, 0, nil, &tamaño) == noErr else { return [] }
        let memoria = UnsafeMutableRawPointer.allocate(byteCount: Int(tamaño), alignment: 16)
        defer { memoria.deallocate() }
        guard AudioObjectGetPropertyData(agregado, &dir, 0, nil, &tamaño, memoria) == noErr else { return [] }
        let lista = UnsafeMutableAudioBufferListPointer(memoria.assumingMemoryBound(to: AudioBufferList.self))
        return lista.map { Int($0.mNumberChannels) }
    }

    func iniciar() throws {
        do {
            try preparar()
            var cadena = Cadena(frecuenciaMuestreo: 48_000)
            cadena.ajustes = .deArranque
            let estado = self.estado
            try revisar(AudioDeviceCreateIOProcIDWithBlock(&proceso, agregado, nil) { _, entrada, _, salida, _ in
                let entradas = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: entrada))
                let salidas = UnsafeMutableAudioBufferListPointer(salida)
                for bloque in salidas { if let d = bloque.mData { memset(d, 0, Int(bloque.mDataByteSize)) } }

                // La captura va después de las entradas propias de la tarjeta.
                guard let toma = entradas.last, toma.mNumberChannels == 2, let origen = toma.mData,
                      let destino = salidas.first, destino.mNumberChannels >= 2, let fin = destino.mData
                else { return }
                let x = origen.assumingMemoryBound(to: Float.self)
                let y = fin.assumingMemoryBound(to: Float.self)
                let paso = Int(destino.mNumberChannels)
                let muestras = min(Int(toma.mDataByteSize) / 8, Int(destino.mDataByteSize) / (4 * paso))

                // Sin esperar: si la interfaz tiene el candado, se usa lo anterior.
                if let nuevos = estado.withLockIfAvailable({ $0.ajustes }) { cadena.ajustes = nuevos }
                var pico: Float = 0
                for i in 0..<muestras {
                    pico = max(pico, abs(x[2 * i]), abs(x[2 * i + 1]))
                    let (l, r) = cadena.procesar(izquierda: x[2 * i], derecha: x[2 * i + 1])
                    y[paso * i] = l
                    y[paso * i + 1] = r
                }
                let maximo = pico
                estado.withLockIfAvailable { $0.pico = max($0.pico, maximo) }
            }, "Preparar el procesado")
            try revisar(AudioDeviceStart(agregado, proceso), "Iniciar el audio")
        } catch {
            detener()
            throw error
        }
    }

    /// Los filtros se calculan para 48 kHz: si alguien cambia la frecuencia, se repone.
    func asegurarFrecuencia() {
        guard agregado != 0,
              let actual = leer(agregado, kAudioDevicePropertyNominalSampleRate, inicial: Float64(0)),
              actual != 48_000 else { return }
        var dir = direccion(kAudioDevicePropertyNominalSampleRate)
        var frecuencia = Float64(48_000)
        AudioObjectSetPropertyData(agregado, &dir, 0, nil, UInt32(MemoryLayout<Float64>.size), &frecuencia)
    }

    func detener() {
        if let proceso {
            AudioDeviceStop(agregado, proceso)
            AudioDeviceDestroyIOProcID(agregado, proceso)
        }
        proceso = nil
        if agregado != 0 { AudioHardwareDestroyAggregateDevice(agregado) }
        if captura != 0 { AudioHardwareDestroyProcessTap(captura) }
        agregado = 0
        captura = 0
    }
}
