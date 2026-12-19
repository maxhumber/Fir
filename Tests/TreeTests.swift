import Foundation
import Testing

@testable import Fir

@Suite("Tree")
struct TreeTests {
    @Test
    func reconnectKeepsTheSelectedVariant() throws {
        try withDefaults { defaults in
            let tree = Tree(defaults: defaults)
            let aurora = try #require(tree.library.preset(id: "fir-aurora-stars"))
            tree.play(aurora)
            let restored = Tree(defaults: defaults)
            restored.adopt(.scene(18192))
            #expect(restored.playing == aurora)
            restored.adopt(.scene(12348))
            #expect(restored.playing?.name == "Sleep")
            let copy = tree.library.duplicate(aurora)
            tree.library.save(copy)
            tree.play(copy)
            tree.adopt(.scene(18192))
            #expect(tree.playing == copy)
        }
    }

    @Test
    func playingAndShowingFollowTheLibrary() throws {
        try withDefaults { defaults in
            let tree = Tree(defaults: defaults)
            let candy = try #require(LightScene.all.first { $0.name == "Candy Cane B" })
            let param = try #require(candy.decodedBytes)
            var edited = candy
            edited.param = param.withSpeed(30).base64
            tree.play(.scene(candy))
            #expect(tree.isShowing(.scene(candy)))
            #expect(tree.isShowing(tree.library.duplicate(.scene(candy))))
            #expect(!tree.isShowing(.scene(edited)))
            tree.setBrightness(0)
            #expect(!tree.isShowing(.scene(candy)))
            tree.setBrightness(80)
            tree.library.save(.scene(edited))
            #expect(tree.playing == .scene(edited))
            tree.library.delete(.scene(edited))
            #expect(tree.playing == tree.library.scenes.first.map(Preset.scene))
        }
    }

    @Test
    func previewPowerAndApplyRequirePairing() async throws {
        try await withAsyncDefaults { defaults in
            let tree = Tree(defaults: defaults)
            let aurora = try #require(tree.library.preset(id: "fir-aurora-stars"))
            let draft = Preset.picture(.preview)
            tree.play(aurora)
            tree.setPower(false)
            #expect(!tree.isOn)
            #expect(tree.brightness == 0)
            tree.preview(draft)
            #expect(tree.isOn)
            #expect(tree.isShowing(draft))
            tree.previewing = nil
            #expect(tree.isShowing(aurora))
            await #expect(throws: Tree.ConnectionError.unpaired) {
                try await tree.apply { tree.setPower(false) }
            }
            #expect(tree.isOn)
        }
    }

    @Test
    func sceneEntitiesListFavoritesFirstAndMatchNames() {
        let library = Library()
        let all = SceneEntity.all(in: library)
        let suggested = SceneEntity.suggested(in: library)
        #expect(all.count == library.presets.count)
        #expect(all.prefix(suggested.count).map(\.id) == suggested.map(\.id))
        let match = all.filter { $0.name.localizedStandardContains("candlelit") }
        #expect(match.map(\.id) == ["fir-candlelit-pine"])
    }
}
