import Foundation

nonisolated struct SceneDraft: Equatable, Sendable {
    var name = "New Scene"
    var effect = Effect.chase
    var colors: [RGB] = [.red, .white]
    var speed = 90
    var direction = 5
    var hasSparkle = false
    var sparkleColor = RGB.white

    static let maxColors = 8

    func makeScene(
        id: String = UUID().uuidString, category: String = "Fir Originals"
    ) -> LightScene {
        var spec = encodeEffect()
        if hasSparkle {
            spec.blocks.append(
                Self.block([0x0a, 50, 0x00, 0x01, 0x00, 0x00, 32], [sparkleColor, sparkleColor])
            )
            if !spec.isComposite {
                spec.code = 18192
                spec.isComposite = true
            }
        }
        let raw =
            spec.isComposite
            ? Self.wrapComposite(spec.blocks, blend: spec.blend, flags: spec.flags)
            : Self.wrapSingle(spec.blocks[0])
        return LightScene(
            name: name,
            category: category,
            type: 5,
            code: spec.code,
            param: Data(raw).base64EncodedString(),
            customID: id
        )
    }

    private func encodeEffect() -> Encoded {
        let palette = colors.isEmpty ? [.white] : colors
        let spd = UInt8(max(1, min(100, speed)))
        let dir = UInt8(max(1, min(10, direction)))
        switch effect {
        case .chase:
            return Encoded(
                code: 18204, blocks: [Self.chaseBlock(palette, speed: spd, direction: dir)]
            )
        case .flow:
            return Encoded(
                code: 18189, blocks: [Self.flowBlock(palette, speed: spd, direction: dir)]
            )
        case .counterChase:
            let split = max(1, palette.count / 2)
            let second = (palette.count > 1) ? Array(palette.dropFirst(split)) : palette
            let a = Self.chaseBlock(Array(palette.prefix(split)), speed: spd, direction: 1)
            let b = Self.chaseBlock(second, speed: spd, direction: 3)
            return Encoded(code: 20386, isComposite: true, blocks: [a, b], blend: 0x03)
        case .swirl:
            let b = Self.block([0x05, 0x05, 0x0d, spd, 0, 0x05, 0, 0, 0, 0], palette)
            return Encoded(code: 18224, blocks: [b])
        case .flame:
            let b = Self.block([0x04, dir, spd, 0x01, 0x00], palette)
            return Encoded(code: 18194, blocks: [b])
        case .ripple:
            let spaced = palette.flatMap { [$0, .off] }
            let b = Self.block([0x06, min(8, dir), spd, 0, 0x1e, 0x05, 0, 0, 0, 0], spaced)
            return Encoded(code: 18196, isComposite: true, blocks: [b])
        case .fireworks:
            let b = Self.block([0x07, 0x03, spd, 0x01, 0x28, 0x05, 0, 0, 0, 0], palette)
            return Encoded(code: 18217, isComposite: true, blocks: [b], blend: 0x01, flags: 0x02)
        case .meteor:
            let b = Self.block(
                [0x09, 0x05, 0x0f, spd, 0, 0x01, 0x02, 0, 0x64, 0], [.off] + palette
            )
            return Encoded(code: 18197, isComposite: true, blocks: [b])
        case .waterfall:
            let b = Self.block([0x11, 0x02, spd], palette)
            return Encoded(code: 20385, isComposite: true, blocks: [b])
        }
    }

    static func block(_ head: [UInt8], _ colors: [RGB]) -> [UInt8] {
        head + [UInt8(colors.count)] + colors.flatMap(\.bytes)
    }

    static func chaseBlock(
        _ colors: [RGB], speed: UInt8, direction: UInt8 = 5, reversed: UInt8 = 0
    ) -> [UInt8] {
        let slots = (colors.count == 1) ? [colors[0], colors[0]] : colors
        return block([0x02, 0x08, direction, speed, reversed, 0x00, 0x00, 0x01], slots)
    }

    static func flowBlock(
        _ colors: [RGB],
        speed: UInt8,
        direction: UInt8 = 5,
        reversed: UInt8 = 0,
        style: UInt8 = 0x03,
        smoothness: UInt8 = 0x48
    ) -> [UInt8] {
        let flag: UInt8 = (style == 0x03) ? 0x01 : 0x00
        return block([0x01, style, direction, speed, reversed, flag, smoothness], colors)
    }

    static func wrapSingle(_ block: [UInt8]) -> [UInt8] {
        [0x49] + littleEndian(block.count) + block
    }

    static func wrapComposite(
        _ blocks: [[UInt8]], blend: UInt8 = 0x02, flags: UInt8 = 0x00
    ) -> [UInt8] {
        let body: [UInt8] =
            [0x0c, UInt8(blocks.count), blend, flags]
            + blocks.flatMap { littleEndian($0.count) + $0 }
        return [0x49] + littleEndian(body.count) + body
    }

    private static func littleEndian(_ value: Int) -> [UInt8] {
        [UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)]
    }

    private struct Encoded {
        var code: Int
        var isComposite = false
        var blocks: [[UInt8]]
        var blend: UInt8 = 0x02
        var flags: UInt8 = 0x00
    }

    nonisolated enum Effect: String, CaseIterable, Identifiable, Sendable {
        case chase = "Chase"
        case flow = "Flow"
        case counterChase = "Counter-Chase"
        case swirl = "Swirl"
        case flame = "Flame"
        case ripple = "Ripple"
        case fireworks = "Fireworks"
        case meteor = "Meteor"
        case waterfall = "Waterfall"

        var id: String {
            rawValue
        }

        var directionRange: ClosedRange<Int>? {
            switch self {
            case .chase, .flow, .flame: 1...10
            case .ripple: 1...8
            default: nil
            }
        }

        var directionTitle: String {
            SceneBytes.directionTitle(for: effectID)
        }

        var effectID: UInt8 {
            switch self {
            case .flow: 0x01
            case .chase, .counterChase: 0x02
            case .flame: 0x04
            case .swirl: 0x05
            case .ripple: 0x06
            case .fireworks: 0x07
            case .meteor: 0x09
            case .waterfall: 0x11
            }
        }
    }
}
