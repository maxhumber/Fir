import SwiftUI
import simd

struct TreeCanvas: View {
    @State private var turn: Float = 0
    @State private var dragStart: Float?
    let renderer: PresetRenderer
    let bulbs: [SIMD3<Float>]

    var body: some View {
        TimelineView(.animation(paused: !renderer.isAnimated)) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .background(.black)
        .gesture(turnGesture)
    }

    private var turnGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { drag in
                let start = dragStart ?? turn
                dragStart = start
                turn = start + Float(drag.translation.width) * 0.012
            }
            .onEnded { _ in dragStart = nil }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let radius = min(size.width, size.height) * 0.009
        for index in bulbs.indices.sorted(by: { depth(of: bulbs[$0]) > depth(of: bulbs[$1]) }) {
            let center = screenPoint(for: bulbs[index], in: size)
            let color = renderer.color(
                at: index, point: bulbs[index], total: bulbs.count, time: time
            )
            let dot = CGRect(
                x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2
            )
            context.fill(
                Path(ellipseIn: dot.insetBy(dx: -radius, dy: -radius)),
                with: .color(color.opacity(0.25))
            )
            context.fill(Path(ellipseIn: dot), with: .color(color))
        }
    }

    private func depth(of bulb: SIMD3<Float>) -> Float {
        2.2 - bulb.x * sin(turn) + bulb.z * cos(turn)
    }

    private func screenPoint(for bulb: SIMD3<Float>, in size: CGSize) -> CGPoint {
        let rotatedX = bulb.x * cos(turn) + bulb.z * sin(turn)
        let scale = Float(min(size.width, size.height)) * 1.9 / depth(of: bulb)
        return CGPoint(
            x: size.width / 2 + Double(rotatedX * scale),
            y: size.height * 0.92 - Double(bulb.y * scale)
        )
    }
}

#Preview {
    TreeCanvas(
        renderer: PresetRenderer(preset: .picture(.preview)),
        bulbs: TreeMap.standard.bulbs
    )
    .preferredColorScheme(.dark)
}
