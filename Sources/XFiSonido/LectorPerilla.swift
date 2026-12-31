import CPerilla
import Foundation
import XFiDSP

/// Consulta la perilla en segundo plano y avisa cada giro en el hilo principal.
final class LectorPerilla: @unchecked Sendable {
    private let cola = DispatchQueue(label: "cl.rmunoz.xfisonido.perilla")
    private var reloj: DispatchSourceTimer?

    func iniciar(alGirar: @escaping @MainActor @Sendable (Tecla) -> Void) {
        detener()
        cola.sync {
            guard perilla_abrir() == 1 else { return }
            // Lo que se giró con la app cerrada no cuenta.
            var vaciados = 0
            while perilla_leer() >= 0 && vaciados < 256 { vaciados += 1 }
        }
        var perilla = Perilla()
        let reloj = DispatchSource.makeTimerSource(queue: cola)
        reloj.schedule(deadline: .now(), repeating: .milliseconds(30))
        reloj.setEventHandler {
            for _ in 0..<16 {
                let codigo = perilla_leer()
                if codigo < 0 { break }
                let ahora = ProcessInfo.processInfo.systemUptime
                if let tecla = perilla.interpretar(codigo: UInt8(codigo), en: ahora) {
                    DispatchQueue.main.async { MainActor.assumeIsolated { alGirar(tecla) } }
                }
            }
        }
        reloj.resume()
        self.reloj = reloj
    }

    func detener() {
        reloj?.cancel()
        reloj = nil
        cola.sync { perilla_cerrar() }
    }
}
