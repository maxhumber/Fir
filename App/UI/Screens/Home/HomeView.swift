import SwiftUI

struct HomeView: View {
    @Environment(Tree.self) private var tree: Tree
    @State private var sheet: Sheet?
    @State private var editing: Preset?
    @AppStorage(DefaultsKey.isOnboarded) private var isOnboarded = false

    var body: some View {
        favorites
            .background(.black)
            .safeAreaBar(edge: .bottom) { ControlBar(sheet: $sheet, editing: $editing) }
            .overlay { onboarding }
            .sheet(item: $sheet, content: sheetContent)
            .sheet(item: $editing) { EditorView(preset: $0) }
            .sensoryFeedback(.success, trigger: tree.status) { _, status in status == .connected }
            .sensoryFeedback(.error, trigger: (tree.failure != nil)) { _, failed in failed }
            .alert(isPresented: hasFailure, error: tree.failure) {
                Button("Retry") {
                    Task { await tree.connect() }
                }
                Button("OK", role: .cancel) {
                    tree.failure = nil
                }
            }
    }

    @ContentBuilder
    private var favorites: some View {
        let items = tree.library.favorites
        if items.isEmpty {
            ContentUnavailableView {
                Label("No Favourites", systemImage: "star")
            } actions: {
                Button("Library") {
                    sheet = .library
                }
            }
        } else {
            favoritesList(items)
        }
    }

    private func favoritesList(_ items: [Preset]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Grid.pt12) {
                ForEach(items) { preset in
                    PresetRow(editing: $editing, preset: preset, isPlaying: tree.isPlaying(preset))
                }
            }
            .padding(.horizontal, Grid.pt20)
            .padding(.vertical, Grid.pt8)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .swipeActionsContainer()
    }

    @ContentBuilder
    private var onboarding: some View {
        if !isOnboarded && (!tree.isPaired || (tree.library.map == nil)) {
            OnboardingView(sheet: $sheet, isOnboarded: $isOnboarded)
        }
    }

    @ContentBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .library: LibraryView()
        case .scan: ScanView()
        }
    }

    private var hasFailure: Binding<Bool> {
        Binding(
            get: { tree.failure != nil },
            set: { if !$0 { tree.failure = nil } }
        )
    }

    enum Sheet: String, Identifiable {
        case library
        case scan

        var id: String {
            rawValue
        }
    }
}

#Preview {
    HomeView()
        .environment(Tree.preview)
        .defaultAppStorage(.preview)
        .preferredColorScheme(.dark)
}
