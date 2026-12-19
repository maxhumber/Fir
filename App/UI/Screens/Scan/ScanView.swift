import ARKit
import RealityKit
import SwiftUI

struct ScanView: View {
    @Environment(\.dismiss) private var dismiss: DismissAction
    @Environment(Tree.self) private var tree: Tree
    @State private var scan: TreeScan?

    var body: some View {
        NavigationStack {
            VStack(spacing: Grid.pt16) {
                viewfinder
                Text(guidance)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: Grid.pt48)
                scanButton
            }
            .padding(Grid.pt16)
            .background(.black)
            .navigationTitle("Map Tree")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { closeButton }
        }
        .alert(isPresented: hasFailure, error: scan?.failure) {}
        .task { await start() }
        .onDisappear { scan?.stop() }
        .interactiveDismissDisabled(isFilming)
        .sensoryFeedback(.success, trigger: sightingCount) { old, new in new > old }
    }

    @ContentBuilder
    private var viewfinder: some View {
        if let scan, ARWorldTrackingConfiguration.isSupported {
            ZStack {
                CameraFeed(session: scan.session)
                Canvas { context, size in
                    drawConeGuide(in: &context, size: size)
                }
                .allowsHitTesting(false)
                if scan.isFilming {
                    progressRing(scan)
                }
            }
            .clipShape(.rect(cornerRadius: Grid.pt24))
        } else {
            ContentUnavailableView("No Camera", systemImage: "camera")
        }
    }

    private var scanButton: some View {
        Button {
            Task { await filmAngle() }
        } label: {
            Text(isFilming ? "Scanning…" : "Scan \(currentAngle.rawValue)")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .foregroundStyle(.black)
        .controlSize(.large)
        .disabled(isFilming || (scan == nil))
    }

    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                dismiss()
            }
            .disabled(isFilming)
        }
    }

    private func progressRing(_ scan: TreeScan) -> some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.2), lineWidth: Grid.pt4)
            Circle()
                .trim(from: 0, to: scan.progress)
                .stroke(.primary, style: StrokeStyle(lineWidth: Grid.pt4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: BlinkCode.dwell), value: scan.progress)
            if scan.isDecoding {
                ProgressView()
            }
        }
        .frame(width: Grid.pt56, height: Grid.pt56)
    }

    private var currentAngle: Angle {
        Angle.allCases[min(sightingCount, Angle.allCases.count - 1)]
    }

    private var guidance: String {
        guard let scan else { return "" }
        if scan.isDecoding { return "Done. You can move." }
        if scan.isFilming { return "Hold still." }
        let found = scan.sightings.last.map { "Found \($0.bulbs.count) bulbs. " } ?? ""
        return found + currentAngle.prompt
    }

    private var isFilming: Bool {
        scan?.isFilming ?? false
    }

    private var sightingCount: Int {
        scan?.sightings.count ?? 0
    }

    private var hasFailure: Binding<Bool> {
        Binding {
            scan?.failure != nil
        } set: {
            if !$0 { scan?.failure = nil }
        }
    }

    private func drawConeGuide(in context: inout GraphicsContext, size: CGSize) {
        let top = CGPoint(x: size.width / 2, y: size.height * 0.1)
        let half = min(size.width * 0.36, size.height * 0.32)
        var cone = Path()
        cone.move(to: top)
        cone.addLine(to: CGPoint(x: top.x + half, y: size.height * 0.86))
        cone.addLine(to: CGPoint(x: top.x - half, y: size.height * 0.86))
        cone.closeSubpath()
        context.stroke(
            cone,
            with: .color(.primary.opacity(0.4)),
            style: StrokeStyle(lineWidth: 1.5, dash: [7, 7])
        )
    }

    private func start() async {
        let next = TreeScan(tree: tree)
        scan = next
        await next.start()
    }

    private func filmAngle() async {
        guard let scan else { return }
        let isFilmed = await scan.film()
        let isLastAngle = (scan.sightings.count == Angle.allCases.count)
        guard isFilmed, isLastAngle else { return }
        guard let map = scan.buildMap() else { return }
        tree.library.map = map
        dismiss()
    }

    private enum Angle: String, CaseIterable {
        case front = "Front"
        case left = "Left"
        case right = "Right"

        var prompt: String {
            switch self {
            case .front: "Fit the tree in the guide."
            case .left: "Step 45° left."
            case .right: "Step 45° right."
            }
        }
    }

    private struct CameraFeed: UIViewRepresentable {
        let session: ARSession

        func makeUIView(context: Context) -> ARView {
            let view = ARView(frame: .zero)
            #if !targetEnvironment(simulator)
            view.automaticallyConfigureSession = false
            view.session = session
            #endif
            return view
        }

        func updateUIView(_ view: ARView, context: Context) {}
    }
}

#Preview {
    ScanView()
        .environment(Tree.preview)
        .preferredColorScheme(.dark)
}
