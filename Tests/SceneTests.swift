import Foundation
import Testing

@testable import Fir

@Test
func sceneCatalogAndDrafts() throws {
    let all = LightScene.all + LightScene.originals
    #expect(!LightScene.all.isEmpty && !LightScene.originals.isEmpty)
    #expect(Set(all.map(\.id)).count == all.count)
    #expect(Set(all.map(\.name)).count == all.count)
    for scene in all {
        #expect(!scene.colors.isEmpty)
        #expect(scene.layers.contains { $0.colors.contains(where: \.isLit) })
        guard scene.type == 2 || scene.type == 5 else { continue }
        let decoded = try #require(scene.decodedBytes)
        #expect(!decoded.colors.isEmpty)
        if scene.type == 5 { #expect(decoded.speed != nil) }
        let count = decoded.colors.count
        let choices = Palette.choices(count: count...count)
        #expect(choices.count >= 5)
        for palette in choices {
            let recolored = decoded.applyingPalette(palette.colors)
            #expect(recolored.colors == palette.colors)
            #expect(recolored.bytes.count == decoded.bytes.count)
        }
    }
    for effect in SceneDraft.Effect.allCases {
        for hasSparkle in [false, true] {
            let draft = SceneDraft(
                name: effect.rawValue,
                effect: effect,
                colors: [.red, RGB(0x00ff00), RGB(0x0000ff)],
                speed: 80,
                hasSparkle: hasSparkle,
                sparkleColor: .white
            )
            let decoded = try #require(draft.makeScene().decodedBytes)
            #expect(!decoded.colors.isEmpty)
            #expect(decoded.speed != nil)
        }
    }
}

@Test
func sceneByteEditing() throws {
    let candy = try #require(LightScene.all.first { $0.name == "Candy Cane B" })
    let parsed = try #require(candy.decodedBytes)
    #expect(parsed.colors == [.red, .white])
    #expect(parsed.speed == 98)
    #expect(parsed.direction == 5)
    let edited =
        parsed
        .applyingPalette([RGB(0x0044ff), .white])
        .withSpeed(50)
        .withDirection(3)
    #expect(edited.colors == [RGB(0x0044ff), .white])
    #expect(edited.speed == 50)
    #expect(edited.direction == 3)
    #expect(edited.bytes.count == parsed.bytes.count)
    let truncated = parsed.applyingPalette([RGB(0x08ffaa), RGB(0x00b4ff), RGB(0x7600ff)])
    #expect(truncated.colors == [RGB(0x08ffaa), RGB(0x00b4ff)])
    #expect(truncated.bytes.count == parsed.bytes.count)
    #expect(SceneBytes.directionLabel(5, effect: 0x02) == "Down Right")
    #expect(SceneBytes.directionLabel(6, effect: 0x02) == "Up Left")
    #expect(SceneBytes.directionLabel(7, effect: 0x02) == "Down Left")
    #expect(SceneBytes.directionLabel(8, effect: 0x02) == "Up Right")
    #expect(SceneBytes.directionLabel(9, effect: 0x02) == "Inward")
    #expect(SceneBytes.directionLabel(10, effect: 0x02) == "Outward")
    #expect(SceneBytes.directionLabel(6, effect: 0x02, isReversed: true) == "Down Right")
    #expect(SceneBytes.directionLabel(9, effect: 0x02, isReversed: true) == "Outward")
}
