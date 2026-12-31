import SwiftUI
import XFiDSP

/// La curva del ecualizador, con un punto por banda que se arrastra arriba o abajo.
struct GraficoEQ: View {
    @Binding var bandas: Bandas
    @State private var tomada: Int?

    private static let desde = 40.0, hasta = 20_000.0
    private static let escala: Float = 15   // dB visibles arriba y abajo
    private static let color = Color.accentColor

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let tamaño = geo.size
                Canvas { lienzo, _ in
                    for db in [-12, -6, 0, 6, 12] {
                        let y = alto(Float(db), tamaño)
                        lienzo.stroke(Path { $0.move(to: .init(x: 0, y: y)); $0.addLine(to: .init(x: tamaño.width, y: y)) },
                                      with: .color(.secondary.opacity(db == 0 ? 0.5 : 0.18)))
                    }
                    var linea = Path()
                    for x in stride(from: 0.0, through: tamaño.width, by: 2) {
                        let hz = Self.desde * pow(Self.hasta / Self.desde, x / tamaño.width)
                        let punto = CGPoint(x: x, y: alto(Float(curva(bandas, en: hz, fs: 48_000)), tamaño))
                        if x == 0 { linea.move(to: punto) } else { linea.addLine(to: punto) }
                    }
                    var relleno = linea
                    relleno.addLine(to: .init(x: tamaño.width, y: alto(0, tamaño)))
                    relleno.addLine(to: .init(x: 0, y: alto(0, tamaño)))
                    lienzo.fill(relleno, with: .color(Self.color.opacity(0.18)))
                    lienzo.stroke(linea, with: .color(Self.color), lineWidth: 2)
                    for (i, hz) in Perfil.frecuencias.enumerated() {
                        let r: CGFloat = tomada == i ? 7 : 5
                        let c = CGPoint(x: ancho(hz, tamaño), y: alto(bandas[i], tamaño))
                        lienzo.fill(Path(ellipseIn: .init(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                                    with: .color(tomada == i ? Self.color : .primary))
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { gesto in
                        let i = tomada ?? Perfil.frecuencias.indices.min {
                            abs(ancho(Perfil.frecuencias[$0], tamaño) - gesto.startLocation.x)
                                < abs(ancho(Perfil.frecuencias[$1], tamaño) - gesto.startLocation.x)
                        }!
                        tomada = i
                        let db = Float(1 - 2 * gesto.location.y / tamaño.height) * Self.escala
                        bandas[i] = (min(Perfil.limite, max(-Perfil.limite, db)) * 2).rounded() / 2
                    }
                    .onEnded { _ in tomada = nil })
                .overlay(alignment: .topLeading) {
                    if let tomada {
                        Text("\(nombre(Perfil.frecuencias[tomada])) Hz  \(bandas[tomada], specifier: "%+.1f") dB")
                            .font(.caption.monospacedDigit()).padding(4)
                    }
                }
            }
            .frame(height: 150)
            GeometryReader { geo in
                ForEach(Perfil.frecuencias, id: \.self) { hz in
                    Text(nombre(hz)).font(.system(size: 9)).foregroundStyle(.secondary)
                        .position(x: ancho(hz, geo.size), y: 6)
                }
            }
            .frame(height: 12)
        }
    }

    private func ancho(_ hz: Double, _ t: CGSize) -> CGFloat {
        t.width * log(hz / Self.desde) / log(Self.hasta / Self.desde)
    }

    private func alto(_ db: Float, _ t: CGSize) -> CGFloat {
        t.height / 2 * (1 - CGFloat(db / Self.escala))
    }

    private func nombre(_ hz: Double) -> String {
        hz >= 1000 ? String(format: "%gk", hz / 1000) : "\(Int(hz))"
    }
}
