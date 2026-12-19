import SwiftUI

struct ControlBar: View {
    @Environment(Tree.self) private var tree: Tree
    @State private var shuffleFeedback = false
    @Binding var sheet: HomeView.Sheet?
    @Binding var editing: Preset?

    var body: some View {
        VStack(alignment: .leading, spacing: Grid.pt16) {
            HStack(spacing: Grid.pt12) {
                VStack(alignment: .leading, spacing: Grid.pt4) {
                    nowPlaying
                    connectionControl
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                buttons
            }
            Slider(value: brightness, in: 0...100)
                .accessibilityLabel("Brightness")
        }
        .padding(Grid.pt16)
        .glassEffect(.regular, in: .rect(cornerRadius: Grid.pt32))
        .padding(.horizontal, Grid.pt12)
        .padding(.bottom, Grid.pt8)
    }

    private var nowPlaying: some View {
        Button {
            editing = tree.playing
        } label: {
            Text(tree.title)
                .font(.headline)
                .foregroundStyle(tree.isOn ? .primary : .secondary)
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(tree.isOn && (tree.playing != nil))
        .accessibilityIdentifier("nowPlaying")
    }

    @ContentBuilder
    private var connectionControl: some View {
        switch tree.status {
        case .unpaired:
            Button {
                Task { await tree.connect() }
            } label: {
                statusLabel("Pair Lights")
            }
            .buttonStyle(.plain)
        case .connecting:
            statusLabel(tree.status.title)
        case .connected, .offline:
            statusMenu
        }
    }

    private var statusMenu: some View {
        Menu {
            if tree.status == .connected {
                Button("Map Tree", systemImage: "cube") {
                    sheet = .scan
                }
            } else {
                Button("Reconnect", systemImage: "antenna.radiowaves.left.and.right") {
                    Task { await tree.connect() }
                }
            }
            Divider()
            Button("Forget Lights", systemImage: "trash", role: .destructive) {
                tree.forget()
            }
        } label: {
            statusLabel(tree.status.title)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("statusMenu")
    }

    @ContentBuilder
    private var buttons: some View {
        circleButton("Library", systemImage: "square.grid.2x2") {
            sheet = .library
        }
        .accessibilityIdentifier("libraryButton")
        circleButton("Shuffle", systemImage: "shuffle") {
            tree.shuffle()
            shuffleFeedback.toggle()
        }
        .sensoryFeedback(.impact, trigger: shuffleFeedback)
        .accessibilityIdentifier("shuffleButton")
    }

    private func statusLabel(_ title: String) -> some View {
        HStack(spacing: Grid.pt8) {
            Circle()
                .fill(statusColor)
                .frame(width: Grid.pt8, height: Grid.pt8)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func circleButton(
        _ title: String, systemImage: String, action: @escaping () -> Void
    ) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.body.weight(.semibold))
            .frame(width: Grid.pt48, height: Grid.pt48)
            .background(Color.primary.opacity(0.12), in: Circle())
            .contentShape(Circle())
            .buttonStyle(.plain)
    }

    private var brightness: Binding<Double> {
        Binding {
            Double(tree.brightness)
        } set: {
            tree.setBrightness(Int($0.rounded()))
        }
    }

    private var statusColor: Color {
        switch tree.status {
        case .connected: .green
        case .connecting: .yellow
        case .offline: .red
        case .unpaired: .orange
        }
    }
}

#Preview {
    @Previewable @State var sheet: HomeView.Sheet?
    @Previewable @State var editing: Preset?
    ControlBar(sheet: $sheet, editing: $editing)
        .environment(Tree.preview)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .preferredColorScheme(.dark)
}
