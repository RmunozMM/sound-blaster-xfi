/// Lectura de la perilla de la Sound Blaster X-Fi Surround 5.1 (041e:3042).
/// Usa el mismo pedido de solo lectura que el controlador de Linux.

/// Abre el acceso. Devuelve 1 si la tarjeta está.
int perilla_abrir(void);
/// Siguiente código pendiente, o -1 si no hay.
int perilla_leer(void);
void perilla_cerrar(void);
