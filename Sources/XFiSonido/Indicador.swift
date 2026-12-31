import AppKit
import SwiftUI

/// Aviso flotante de volumen: macOS no muestra el suyo cuando la salida no tiene control.
@MainActor
final class Indicador {
    private var panel: NSPanel?
    private var ocultar: Task<Void, Never>?

    func mostrar(nivel: Float, silencio: Bool) {
        let panel = self.panel ?? crear()
        self.panel = panel
        panel.contentView = NSHostingView(rootView: Aviso(nivel: nivel, silencio: silencio))
        if let pantalla = NSScreen.main {
            let area = pantalla.visibleFrame
            panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 80))
        }
        panel.orderFrontRegardless()
        ocultar?.cancel()
        ocultar = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { panel.orderOut(nil) }
        }
    }

    private func crear() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 64),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }
}

private struct Aviso: View {
    let nivel: Float
    let silencio: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: silencio ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.title2).frame(width: 30)
            ProgressView(value: silencio ? 0 : Double(nivel))
            Text(silencio ? "0 %" : "\(Int((nivel * 100).rounded())) %")
                .monospacedDigit().frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(width: 260, height: 64)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}
