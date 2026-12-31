import AudioToolbox
import CoreAudio

struct ErrorAudio: Error, CustomStringConvertible {
    let description: String
}

func revisar(_ estado: OSStatus, _ que: String) throws {
    if estado != noErr { throw ErrorAudio(description: "\(que) falló (código \(estado))") }
}

func direccion(_ selector: AudioObjectPropertySelector,
               _ ambito: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: ambito, mElement: kAudioObjectPropertyElementMain)
}

/// Lee una propiedad de tamaño fijo. Devuelve nil si no existe.
func leer<T: BitwiseCopyable>(_ objeto: AudioObjectID, _ selector: AudioObjectPropertySelector,
                              _ ambito: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                              inicial: T) -> T? {
    var dir = direccion(selector, ambito)
    var valor = inicial
    var tamaño = UInt32(MemoryLayout<T>.size)
    let estado = withUnsafeMutablePointer(to: &valor) {
        AudioObjectGetPropertyData(objeto, &dir, 0, nil, &tamaño, $0)
    }
    return estado == noErr ? valor : nil
}

func leerTexto(_ objeto: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var dir = direccion(selector)
    var texto: Unmanaged<CFString>?
    var tamaño = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    let estado = withUnsafeMutablePointer(to: &texto) {
        AudioObjectGetPropertyData(objeto, &dir, 0, nil, &tamaño, $0)
    }
    return estado == noErr ? texto?.takeRetainedValue() as String? : nil
}

func dispositivos() -> [AudioObjectID] {
    var dir = direccion(kAudioHardwarePropertyDevices)
    let sistema = AudioObjectID(kAudioObjectSystemObject)
    var tamaño: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(sistema, &dir, 0, nil, &tamaño) == noErr else { return [] }
    var lista = [AudioObjectID](repeating: 0, count: Int(tamaño) / MemoryLayout<AudioObjectID>.size)
    let estado = lista.withUnsafeMutableBytes {
        AudioObjectGetPropertyData(sistema, &dir, 0, nil, &tamaño, $0.baseAddress!)
    }
    return estado == noErr ? lista : []
}

/// La salida de la X-Fi (la tarjeta aparece además como un dispositivo de entrada aparte).
func buscarXFi() -> AudioObjectID? {
    dispositivos().first { d in
        guard leerTexto(d, kAudioObjectPropertyName)?.contains("X-Fi") == true else { return false }
        var dir = direccion(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput)
        var tamaño: UInt32 = 0
        return AudioObjectGetPropertyDataSize(d, &dir, 0, nil, &tamaño) == noErr && tamaño > 0
    }
}

func salidaElegida() -> AudioObjectID? {
    leer(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice,
         inicial: AudioObjectID(0))
}

/// Si alguna otra app está enviando audio ahora.
func otrosEstanReproduciendo() -> Bool {
    var dir = direccion(kAudioHardwarePropertyProcessObjectList)
    let sistema = AudioObjectID(kAudioObjectSystemObject)
    var tamaño: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(sistema, &dir, 0, nil, &tamaño) == noErr else { return false }
    var procesos = [AudioObjectID](repeating: 0, count: Int(tamaño) / MemoryLayout<AudioObjectID>.size)
    let estado = procesos.withUnsafeMutableBytes {
        AudioObjectGetPropertyData(sistema, &dir, 0, nil, &tamaño, $0.baseAddress!)
    }
    guard estado == noErr else { return false }
    return procesos.contains {
        leer($0, kAudioProcessPropertyIsRunningOutput, inicial: UInt32(0)) == 1
            && leer($0, kAudioProcessPropertyPID, inicial: pid_t(0)) != getpid()
    }
}

/// Volumen y silencio de la salida elegida en el Mac, que es lo que mueven las teclas.
func volumenDelMac(ignorando xfi: AudioObjectID) -> (volumen: Float?, silencio: Bool) {
    guard let salida = salidaElegida(), salida != xfi else { return (nil, false) }
    let volumen = leer(salida, kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                       kAudioObjectPropertyScopeOutput, inicial: Float32(0))
    let silencio = leer(salida, kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, inicial: UInt32(0))
    return (volumen, silencio == 1)
}
