// Salida virtual «XFi Sonido»: solo presenta volumen y silencio. El audio se
// descarta; la app lo captura antes con un tap sobre este dispositivo.
#include <aspl/Driver.hpp>
#include <CoreAudio/AudioServerPlugIn.h>

namespace {
std::shared_ptr<aspl::Driver> Crear()
{
    auto context = std::make_shared<aspl::Context>();
    aspl::DeviceParameters p;
    p.Name = "XFi Sonido";
    p.Manufacturer = "RMunozM";
    p.DeviceUID = "cl.rmunoz.xfisonido.salida";
    p.SampleRate = 48000;
    p.ChannelCount = 2;
    p.EnableMixing = true;
    auto device = std::make_shared<aspl::Device>(context, p);
    device->AddStreamWithControlsAsync(aspl::Direction::Output);
    auto plugin = std::make_shared<aspl::Plugin>(context);
    plugin->AddDevice(device);
    return std::make_shared<aspl::Driver>(context, plugin);
}
}

extern "C" void* XFiEntrada(CFAllocatorRef, CFUUIDRef tipo)
{
    if (!CFEqual(tipo, kAudioServerPlugInTypeUUID)) return nullptr;
    static std::shared_ptr<aspl::Driver> driver = Crear();
    return driver->GetReference();
}
