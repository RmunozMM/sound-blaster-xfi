#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/usb/IOUSBLib.h>
#include "CPerilla.h"

static IOUSBDeviceInterface **tarjeta = 0;

int perilla_abrir(void) {
    perilla_cerrar();
    CFMutableDictionaryRef filtro = IOServiceMatching("IOUSBHostDevice");
    int fabricante = 0x041e, producto = 0x3042;
    CFNumberRef f = CFNumberCreate(0, kCFNumberIntType, &fabricante);
    CFNumberRef p = CFNumberCreate(0, kCFNumberIntType, &producto);
    CFDictionarySetValue(filtro, CFSTR("idVendor"), f);
    CFDictionarySetValue(filtro, CFSTR("idProduct"), p);
    CFRelease(f);
    CFRelease(p);
    io_service_t servicio = IOServiceGetMatchingService(kIOMainPortDefault, filtro);
    if (!servicio) return 0;

    IOCFPlugInInterface **plugin = 0;
    SInt32 puntaje;
    kern_return_t estado = IOCreatePlugInInterfaceForService(
        servicio, kIOUSBDeviceUserClientTypeID, kIOCFPlugInInterfaceID, &plugin, &puntaje);
    IOObjectRelease(servicio);
    if (estado != KERN_SUCCESS || !plugin) return 0;
    (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&tarjeta);
    (*plugin)->Release(plugin);
    return tarjeta != 0;
}

int perilla_leer(void) {
    if (!tarjeta) return -1;
    unsigned char dato = 0;
    IOUSBDevRequest pedido = {0};
    pedido.bmRequestType = 0xA1;  /* entrada, clase, interfaz */
    pedido.bRequest = 0x85;       /* GET_MEM */
    pedido.wLength = 1;
    pedido.pData = &dato;
    /* Sin nada pendiente, la tarjeta rechaza el pedido. */
    if ((*tarjeta)->DeviceRequest(tarjeta, &pedido) != kIOReturnSuccess || pedido.wLenDone != 1) return -1;
    return dato;
}

void perilla_cerrar(void) {
    if (tarjeta) (*tarjeta)->Release(tarjeta);
    tarjeta = 0;
}
