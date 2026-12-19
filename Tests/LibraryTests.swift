import Foundation
import Testing

@testable import Fir

@Suite("Library")
struct LibraryTests {
    @Test
    func builtInEditDeleteAndRestore() throws {
        var library = Library()
        let original = try #require(LightScene.originals.first)
        #expect(library.origin(of: .scene(original)) == .original)
        let candy = try #require(LightScene.all.first { $0.name == "Candy Cane B" })
        #expect(library.origin(of: .scene(candy)) == nil)
        let param = try #require(candy.decodedBytes)
        var edited = candy
        edited.param = param.withSpeed(40).base64
        library.save(.scene(edited))
        #expect(library.origin(of: .scene(edited)) == .edited)
        #expect(library.preset(id: candy.id) == .scene(edited))
        var reverted = edited
        let builtIn = try #require(library.builtIn(edited))
        reverted.param = builtIn.param
        library.save(.scene(reverted))
        #expect(library.origin(of: .scene(reverted)) == nil)
        library.save(.scene(edited))
        library.delete(.scene(edited))
        #expect(library.deleted.count == 1)
        #expect(library.preset(id: candy.id) == nil)
        library.restoreDeleted()
        #expect(library.deleted.isEmpty)
        #expect(library.preset(id: candy.id) == .scene(candy))
    }

    @Test
    func renameBuiltInAndReset() throws {
        try withDefaults { defaults in
            let tree = Tree(defaults: defaults)
            let candy = try #require(LightScene.all.first { $0.name == "Candy Cane B" })
            var renamed = candy
            renamed.name = "Stripes"
            tree.library.save(.scene(renamed))
            #expect(tree.library.origin(of: .scene(renamed)) == .edited)
            #expect(Tree(defaults: defaults).library.preset(id: candy.id)?.name == "Stripes")
            tree.library.save(.scene(candy))
            #expect(tree.library.origin(of: .scene(candy)) == nil)
            tree.library.save(.scene(renamed))
            tree.library.reset()
            #expect(tree.library.preset(id: candy.id) == .scene(candy))
        }
    }

    @Test
    func customPresetsAndPersistence() throws {
        try withDefaults { defaults in
            let tree = Tree(defaults: defaults)
            var picture = Picture.preview
            tree.library.save(.picture(picture))
            #expect(tree.library.origin(of: .picture(picture)) == .custom)
            #expect(tree.library.isFavorite(.picture(picture)))
            picture.name = "Updated Cane"
            tree.library.save(.picture(picture))
            #expect(tree.library.presets.filter { $0.id == picture.id }.count == 1)
            #expect(tree.library.favoriteIDs.filter { $0 == picture.id }.count == 1)
            let removed = try #require(LightScene.all.first { $0.name == "Reading" })
            tree.library.map = TreeMap.standard
            tree.library.delete(.scene(removed))
            let restored = Tree(defaults: defaults)
            #expect(restored.library.preset(id: picture.id) == .picture(picture))
            #expect(restored.library.map == TreeMap.standard)
            #expect(restored.library.preset(id: removed.id) == nil)
            restored.library.delete(.picture(picture))
            #expect(restored.library.preset(id: picture.id) == nil)
            #expect(!restored.library.isFavorite(.picture(picture)))
        }
    }
}

func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
    let suite = "fir.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    try body(defaults)
}

func withAsyncDefaults(_ body: (UserDefaults) async throws -> Void) async throws {
    let suite = "fir.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    try await body(defaults)
}
