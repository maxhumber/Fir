import SwiftUI

struct OnboardingView: View {
    @Environment(Tree.self) private var tree: Tree
    @Binding var sheet: HomeView.Sheet?
    @Binding var isOnboarded: Bool

    var body: some View {
        ContentUnavailableView(step.title, systemImage: step.systemImage, description: detail)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .safeAreaBar(edge: .bottom) { actions }
            .tint(.primary)
    }

    private var detail: Text {
        Text(step.detail)
    }

    private var actions: some View {
        VStack(spacing: Grid.pt16) {
            Button("Not Now") {
                isOnboarded = true
            }
            .foregroundStyle(.secondary)
            Button(action: start) {
                Text(step.buttonTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .foregroundStyle(.black)
            .controlSize(.large)
            .disabled(step.isDisabled)
        }
        .padding(.horizontal, Grid.pt20)
        .padding(.bottom, Grid.pt8)
    }

    private var step: Step {
        if tree.isPaired {
            Step(
                title: "Map Your Tree",
                systemImage: "cube",
                detail: "Film the tree from a few sides so Fir knows where each bulb is.",
                buttonTitle: "Map Tree",
                isDisabled: (tree.status != .connected)
            )
        } else {
            Step(
                title: "Pair Your Lights",
                systemImage: "antenna.radiowaves.left.and.right",
                detail: "Turn on your lights and keep your phone nearby.",
                buttonTitle: "Pair Lights",
                isDisabled: (tree.status == .connecting)
            )
        }
    }

    private func start() {
        if tree.isPaired {
            sheet = .scan
        } else {
            Task { await tree.connect() }
        }
    }

    private struct Step {
        let title: String
        let systemImage: String
        let detail: String
        let buttonTitle: String
        let isDisabled: Bool
    }
}

#Preview {
    @Previewable @State var sheet: HomeView.Sheet?
    @Previewable @State var isOnboarded = false
    OnboardingView(sheet: $sheet, isOnboarded: $isOnboarded)
        .environment(Tree.preview)
        .preferredColorScheme(.dark)
}
