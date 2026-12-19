import SwiftUI

struct LibraryView: View {
    @Environment(\.dismiss) private var dismiss: DismissAction
    @Environment(Tree.self) private var tree: Tree
    @State private var filter = Filter.all
    @State private var editing: Preset?
    @State private var isComposing = false
    @State private var isConfirmingReset = false

    var body: some View {
        NavigationStack {
            presetList
                .background(.black)
                .navigationTitle("Library")
                .navigationSubtitle(filter.subtitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .sheet(item: $editing) { EditorView(preset: $0) }
        .sheet(isPresented: $isComposing) { EditorView() }
        .confirmationDialog(
            "Reset all scenes?", isPresented: $isConfirmingReset, titleVisibility: .visible
        ) {
            Button("Reset All Scenes", role: .destructive) {
                tree.library.reset()
            }
        } message: {
            Text("Restores deleted scenes, edits and favourites.")
        }
    }

    private var presetList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Grid.pt12) {
                ForEach(filteredPresets) { preset in
                    PresetRow(editing: $editing, preset: preset, isPlaying: tree.isPlaying(preset))
                }
            }
            .padding(.horizontal, Grid.pt20)
            .padding(.vertical, Grid.pt16)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .swipeActionsContainer()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                dismiss()
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("New Scene", systemImage: "plus") {
                isComposing = true
            }
            .accessibilityIdentifier("newSceneButton")
            optionsMenu
        }
    }

    @ContentBuilder
    private var optionsMenu: some View {
        let deletedCount = tree.library.deleted.count
        Menu("Library Options", systemImage: "ellipsis") {
            filterMenu
            if deletedCount > 0 {
                Button(
                    "Restore Deleted (\(deletedCount))",
                    systemImage: "arrow.uturn.backward",
                    action: { tree.library.restoreDeleted() }
                )
            }
            Button(
                "Reset All Scenes",
                systemImage: "arrow.counterclockwise",
                role: .destructive,
                action: { isConfirmingReset = true }
            )
        }
    }

    private var filterMenu: some View {
        Menu("Filter", systemImage: "line.3.horizontal.decrease.circle") {
            Picker("Filter", selection: $filter) {
                Text("All")
                    .tag(Filter.all)
                ForEach(Preset.Origin.allCases, id: \.self) {
                    Text($0.rawValue)
                        .tag(Filter.origin($0))
                }
                Section {
                    ForEach(tree.library.stockCategories, id: \.self) {
                        Text($0)
                            .tag(Filter.category($0))
                    }
                }
            }
            .pickerStyle(.inline)
        }
    }

    private var filteredPresets: [Preset] {
        tree.library.presets
            .filter(matchesFilter)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func matchesFilter(_ preset: Preset) -> Bool {
        switch (filter, preset) {
        case (.all, _):
            true
        case (.origin(let origin), _):
            tree.library.origin(of: preset) == origin
        case (.category(let name), .scene(let scene)):
            scene.category == name
        case (.category, .picture):
            false
        }
    }

    private enum Filter: Hashable {
        case all
        case origin(Preset.Origin)
        case category(String)

        var subtitle: String {
            switch self {
            case .all: "All"
            case .origin(let origin): origin.rawValue
            case .category(let name): name
            }
        }
    }
}

#Preview {
    LibraryView()
        .environment(Tree.preview)
        .preferredColorScheme(.dark)
}
