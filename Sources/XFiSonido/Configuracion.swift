import ApplicationServices
import Combine
import ServiceManagement
import SwiftUI

/// La ventana que aparece al abrir la app: arranque, permisos y todo el sonido.
struct Configuracion: View {
    @ObservedObject var modelo: Modelo
    @State private var inicio = SMAppService.mainApp.status
    @State private var accesibilidad = AXIsProcessTrusted()
    @State private var error: String?
    private let refresco = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Arranque").font(.headline)
                Toggle("Abrir al iniciar sesión", isOn: Binding(get: { inicio == .enabled }, set: cambiarInicio))
                    .toggleStyle(.switch)
                if inicio == .requiresApproval {
                    aviso("macOS pide que lo apruebes en Ítems de inicio.", boton: "Abrir Ítems de inicio") {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let error { Text(error).font(.caption).foregroundStyle(.red) }

                Text("Permisos").font(.headline).padding(.top, 6)
                HStack {
                    Label(accesibilidad ? "Accesibilidad concedida (teclas de volumen)" : "Falta Accesibilidad (teclas de volumen)",
                          systemImage: accesibilidad ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(accesibilidad ? Color.green : Color.orange)
                    Spacer()
                    if !accesibilidad { Button("Abrir") { abrirPrivacidad("Privacy_Accessibility") } }
                }
                HStack {
                    Text("Grabación de audio del sistema: si no suena, revísalo aquí.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Abrir") { abrirPrivacidad("Privacy_ScreenCapture") }
                }
            }
            .padding(14)
            Divider()
            Panel(modelo: modelo, enVentana: true)
        }
        .frame(width: 400)
        .onReceive(refresco) { _ in
            inicio = SMAppService.mainApp.status
            accesibilidad = AXIsProcessTrusted()
        }
    }

    private func cambiarInicio(_ activar: Bool) {
        do {
            if activar { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        inicio = SMAppService.mainApp.status
    }

    private func abrirPrivacidad(_ seccion: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(seccion)")!)
    }

    private func aviso(_ texto: String, boton: String, accion: @escaping () -> Void) -> some View {
        HStack {
            Text(texto).font(.caption).foregroundStyle(.orange)
            Spacer()
            Button(boton, action: accion)
        }
    }
}

@MainActor
final class Delegado: NSObject, NSApplicationDelegate {
    let modelo = Modelo()
    private var ventana: NSWindow?

    func applicationDidFinishLaunching(_ aviso: Notification) {
        // Al iniciar sesión arranca callada; abierta a mano, muestra la ventana.
        let evento = NSAppleEventManager.shared().currentAppleEvent
        let porInicio = evento?.eventID == kAEOpenApplication
            && evento?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !porInicio { mostrarConfiguracion() }
    }

    /// Abrir la app cuando ya está en marcha trae la ventana.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        mostrarConfiguracion()
        return false
    }

    func mostrarConfiguracion() {
        if ventana == nil {
            let nueva = NSWindow(contentViewController: NSHostingController(rootView: Configuracion(modelo: modelo)))
            nueva.title = "XFi Sonido"
            nueva.styleMask = [.titled, .closable, .miniaturizable]
            nueva.isReleasedWhenClosed = false
            nueva.center()
            ventana = nueva
        }
        NSApp.activate(ignoringOtherApps: true)
        ventana?.makeKeyAndOrderFront(nil)
    }
}
