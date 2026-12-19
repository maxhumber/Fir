import AppIntents
import SwiftUI

@main
struct FirApp: App {
    @State private var tree: Tree

    init() {
        let tree = Tree()
        AppDependencyManager.shared.add(dependency: tree)
        _tree = State(initialValue: tree)
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(tree)
                .task { await tree.run() }
                .task(id: sceneIndexKey) { await updateShortcuts() }
                .tint(.primary)
                .preferredColorScheme(.dark)
        }
    }

    private var sceneIndexKey: [String] {
        tree.library.presets.map { "\($0.id):\($0.name)" } + tree.library.favoriteIDs
    }

    private func updateShortcuts() async {
        FirShortcuts.updateAppShortcutParameters()
        await SceneEntity.index(in: tree.library)
    }
}
