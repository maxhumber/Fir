import Foundation

nonisolated struct LightScene: Codable, Hashable, Identifiable, Sendable {
    var name: String
    let category: String
    let type: Int
    let code: Int
    var param: String
    var customID: String?

    static let all: [LightScene] = {
        let url = Bundle.main.url(forResource: "Scenes", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([LightScene].self, from: data)) ?? []
    }()

    static let startingFavorites = [
        "fir-candlelit-pine",
        "fir-heirloom-c9",
        "fir-first-snow",
        "scene-18204",
        "fir-fireplace-sparks",
        "fir-blue-hour",
        "fir-aurora-stars",
        "fir-peppermint-swirl",
        "fir-midnight-fireworks",
        "scene-99",
    ]

    static let preview = SceneDraft(name: "Candy Cane").makeScene(id: "preview")

    private static let type0Colors: [Int: [RGB]] = [
        1: [RGB(0xff5a1f), RGB(0xff9a3c), RGB(0xa940a8), RGB(0x3b2c85)],
        4: [RGB(0x264dff), RGB(0x6b3fa0), RGB(0x00a8e8)],
        7: [RGB(0xff4d88), RGB(0xd932b8), RGB(0xff99cc)],
        8: [.white, RGB(0xffd166), RGB(0x7dc4ff)],
        9: [RGB(0xffb347), RGB(0xff8c32), RGB(0xffd9a0)],
        10: [RGB(0x41e5af), RGB(0x5aacf7), RGB(0xa978ff)],
        16: [RGB(0xff3b5c), RGB(0xffca3a), RGB(0x00d9ff), RGB(0x8ac926)],
        21: [.red, RGB(0x00ff00), RGB(0x0066ff), RGB(0xffff00)],
        22: [.red, RGB(0xff7f00), RGB(0xffff00), RGB(0x00ff00), RGB(0x0066ff), RGB(0x8b00ff)],
        99: [RGB(0xfff4e0)],
    ]

    var id: String {
        customID ?? "scene-\(code)"
    }

    var decodedBytes: SceneBytes? {
        SceneBytes(type: type, base64: param)
    }

    var isEditable: Bool {
        decodedBytes != nil
    }

    var colors: [RGB] {
        decodedBytes?.colors ?? Self.type0Colors[code] ?? [.warmWhite]
    }

    var layers: [PreviewLayer] {
        if let decoded = decodedBytes, !decoded.layers.isEmpty {
            return decoded.layers
        }
        return Self.type0Layers(code: code, type: type)
    }

    private static func type0Layers(code: Int, type: Int) -> [PreviewLayer] {
        let palette = type0Colors[code] ?? [.warmWhite]
        switch code {
        case 99:
            return [PreviewLayer(motion: .still, colors: palette, speed: 1)]
        case 9:
            return [PreviewLayer(motion: .flame, colors: palette, speed: 56, direction: 1)]
        case 8:
            return [PreviewLayer(motion: .twinkle, colors: palette, speed: 52)]
        case 1:
            return [PreviewLayer(motion: .flow, colors: palette, speed: 34, direction: 2)]
        case 4, 10:
            return [PreviewLayer(motion: .breathe, colors: palette, speed: 32, direction: 1)]
        case 7:
            let sparkle = PreviewLayer(
                motion: .sparkle, colors: [RGB(0xffe4f2), .white], speed: 36, density: 0.22
            )
            return [PreviewLayer(motion: .flow, colors: palette, speed: 38), sparkle]
        case 16, 21, 22:
            return [PreviewLayer(motion: .chase, colors: palette, speed: 66)]
        default:
            return [PreviewLayer(motion: (type == 2) ? .flow : .chase, colors: palette)]
        }
    }
}
