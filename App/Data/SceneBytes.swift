import Foundation

nonisolated struct SceneBytes: Equatable, Sendable {
    let type: Int
    let bytes: [UInt8]
    let colors: [RGB]
    let colorOffsets: [Int]
    let speedOffsets: [Int]
    let directionOffset: Int?
    let directionRange: ClosedRange<Int>?
    let effectID: UInt8?
    let layers: [PreviewLayer]

    var base64: String {
        Data(bytes).base64EncodedString()
    }

    var speed: Int? {
        guard let first = speedOffsets.first, first < bytes.count else { return nil }
        return max(1, min(100, Int(bytes[first])))
    }

    var direction: Int? {
        guard let offset = directionOffset, offset < bytes.count else { return nil }
        return Int(bytes[offset])
    }

    var directionTitle: String {
        Self.directionTitle(for: effectID)
    }

    func directionLabel(_ code: Int) -> String {
        Self.directionLabel(code, effect: effectID, isReversed: (layers.first?.isReversed == true))
    }

    func applyingPalette(_ palette: [RGB]) -> SceneBytes {
        guard !palette.isEmpty, !colors.isEmpty else { return self }
        let pairs = colors.enumerated().map {
            ($0.element, palette[$0.offset % palette.count].clampedNonZero)
        }
        let map = Dictionary(uniqueKeysWithValues: pairs)
        return SceneBytes(type: type, data: mappedColors { map[$0] ?? $0 }) ?? self
    }

    func withSpeed(_ newSpeed: Int) -> SceneBytes {
        guard let first = speedOffsets.first else { return self }
        let clamped = max(1, min(100, newSpeed))
        let oldPrimary = Double(max(1, Int(bytes[first])))
        var next = bytes
        next[first] = UInt8(clamped)
        for offset in speedOffsets.dropFirst() {
            let scaled = (Double(bytes[offset]) * Double(clamped) / oldPrimary).rounded()
            next[offset] = UInt8(max(1, min(100, Int(scaled))))
        }
        return SceneBytes(type: type, data: Data(next)) ?? self
    }

    func withDirection(_ newDirection: Int) -> SceneBytes {
        guard let offset = directionOffset, let range = directionRange else { return self }
        guard offset < bytes.count else { return self }
        var next = bytes
        next[offset] = UInt8(max(range.lowerBound, min(range.upperBound, newDirection)))
        return SceneBytes(type: type, data: Data(next)) ?? self
    }

    func mappedColors(_ transform: (RGB) -> RGB) -> Data {
        var next = bytes
        for offset in colorOffsets {
            let current = RGB(bytes: next, at: offset)
            if current.isLit {
                next.replaceSubrange(offset..<offset + 3, with: transform(current).bytes)
            }
        }
        return Data(next)
    }

    static func directionTitle(for effect: UInt8?) -> String {
        ((effect == 0x03) || (effect == 0x04) || (effect == 0x06)) ? "Style" : "Direction"
    }

    static func directionLabel(_ code: Int, effect: UInt8?, isReversed: Bool = false) -> String {
        if directionTitle(for: effect) == "Style" { return "Style \(code)" }
        let isDirectional = (effect == 0x01) || (effect == 0x02)
        guard isDirectional, let dir = Direction(rawValue: code) else { return "Direction \(code)" }
        return (isReversed ? dir.reversed : dir).title
    }

    nonisolated enum Direction: Int, CaseIterable, Sendable {
        case up = 1
        case down
        case right
        case left
        case downRight
        case upLeft
        case downLeft
        case upRight
        case inward
        case outward

        var reversed: Direction {
            let raw = rawValue.isMultiple(of: 2) ? (rawValue - 1) : (rawValue + 1)
            return Direction(rawValue: raw) ?? self
        }

        var title: String {
            switch self {
            case .up: "Up"
            case .down: "Down"
            case .right: "Right"
            case .left: "Left"
            case .downRight: "Down Right"
            case .upLeft: "Up Left"
            case .downLeft: "Down Left"
            case .upRight: "Up Right"
            case .inward: "Inward"
            case .outward: "Outward"
            }
        }
    }
}

nonisolated extension SceneBytes {
    init?(type: Int, base64: String) {
        guard let data = Data(base64Encoded: base64), !data.isEmpty else { return nil }
        self.init(type: type, data: data)
    }

    init?(type: Int, data: Data) {
        let raw = Array(data)
        let parsed: SceneBytes? =
            switch type {
            case 2:
                Self.parseType2(raw)
            case 5:
                Self.parseType5(raw)
            default:
                nil
            }
        guard let parsed else { return nil }
        self = parsed
    }

    // MARK: - Type 2

    fileprivate static func parseType2(_ raw: [UInt8]) -> SceneBytes? {
        guard !raw.isEmpty else { return nil }
        var cursor = 1
        var rawLayers: [Type2Layer] = []
        for _ in 0..<Int(raw[0]) {
            guard let layer = Type2Layer(raw, at: cursor) else { return nil }
            rawLayers.append(layer)
            cursor = layer.end
        }
        guard cursor == raw.count else { return nil }
        let offsets = rawLayers.flatMap(\.offsets)
        let colors = uniqueLitColors(in: raw, at: offsets)
        return SceneBytes(
            type: 2,
            bytes: raw,
            colors: colors,
            colorOffsets: offsets,
            speedOffsets: [],
            directionOffset: nil,
            directionRange: nil,
            effectID: nil,
            layers: decodeType2Layers(rawLayers)
        )
    }

    private static func decodeType2Layers(_ rawLayers: [Type2Layer]) -> [PreviewLayer] {
        let lit = rawLayers.filter { $0.colors.contains(where: \.isLit) }
        guard !lit.isEmpty else { return [PreviewLayer(motion: .still, colors: [.warmWhite])] }
        var layers = lit.enumerated().map { $0.element.decode(at: $0.offset) }
        if layers.allSatisfy({ $0.density < 1 }) {
            layers[0].motion = .twinkle
            layers[0].density = 1
        }
        return layers
    }

    // MARK: - Type 5

    fileprivate static func parseType5(_ raw: [UInt8]) -> SceneBytes? {
        let hasValidLength = (raw.count >= 4) && (raw[0] == 0x49)
        guard hasValidLength, raw.count == 3 + (Int(raw[1]) | Int(raw[2]) << 8) else { return nil }
        guard let ranges = type5Ranges(raw) else { return nil }
        let blocks = ranges.compactMap { Type5Block(raw, range: $0) }
        guard blocks.count == ranges.count else { return nil }
        return makeType5(raw: raw, blocks: blocks)
    }

    private static func makeType5(raw: [UInt8], blocks: [Type5Block]) -> SceneBytes {
        let baseBlocks = blocks.filter { $0.effect != 0x0a }
        let sparkles = blocks.filter { $0.effect == 0x0a }
        let primary = baseBlocks.first ?? blocks.first
        let offsets = blocks.flatMap(\.offsets)
        let colors = uniqueLitColors(in: raw, at: offsets)
        let allSpeeds = blocks.map(\.speedOffset)
        let speeds = primary.map { block in
            [block.speedOffset] + allSpeeds.filter { $0 != block.speedOffset }
        }
        return SceneBytes(
            type: 5,
            bytes: raw,
            colors: colors,
            colorOffsets: offsets,
            speedOffsets: speeds ?? allSpeeds,
            directionOffset: primary?.directionOffset,
            directionRange: primary?.directionRange,
            effectID: primary?.effect,
            layers: (baseBlocks + sparkles).map(\.layer)
        )
    }

    private static func type5Ranges(_ raw: [UInt8]) -> [Range<Int>]? {
        guard raw[3] == 0x0c else { return [3..<raw.count] }
        guard raw.count >= 7 else { return nil }
        var cursor = 7
        var ranges: [Range<Int>] = []
        for _ in 0..<Int(raw[4]) {
            guard cursor + 2 <= raw.count else { return nil }
            let length = Int(raw[cursor]) | (Int(raw[cursor + 1]) << 8)
            cursor += 2
            guard length >= 4, cursor + length <= raw.count else { return nil }
            ranges.append(cursor..<(cursor + length))
            cursor += length
        }
        return (cursor == raw.count) ? ranges : nil
    }

    private static func uniqueLitColors(in bytes: [UInt8], at offsets: [Int]) -> [RGB] {
        var result: [RGB] = []
        for offset in offsets {
            let color = RGB(bytes: bytes, at: offset)
            if color.isLit, !result.contains(color) { result.append(color) }
        }
        return result
    }
}

nonisolated private struct Type2Layer {
    let header: [UInt8]
    let colors: [RGB]
    let footer: [UInt8]
    let offsets: [Int]
    let end: Int

    init?(_ raw: [UInt8], at cursor: Int) {
        guard cursor < raw.count else { return nil }
        let start = cursor + 1
        let end = start + Int(raw[cursor])
        guard end - start >= 11, end <= raw.count else { return nil }
        let bodyEnd = end - 7
        let count = (1..<20).first { n in
            let pos = bodyEnd - 1 - n * 3
            return (pos >= start) && (Int(raw[pos]) == n)
        }
        guard let count else { return nil }
        let countPos = bodyEnd - 1 - count * 3
        self.offsets = (0..<count).map { countPos + 1 + $0 * 3 }
        self.header = Array(raw[start..<countPos])
        self.colors = offsets.map { RGB(bytes: raw, at: $0) }
        self.footer = Array(raw[bodyEnd..<end])
        self.end = end
    }

    func decode(at index: Int) -> PreviewLayer {
        movingLayer ?? scatterLayer ?? ambientLayer(at: index)
    }

    private var movingLayer: PreviewLayer? {
        let f0 = footer.first ?? 0
        let f3 = (footer.count > 3) ? footer[3] : 0
        let v1 = footerVelocity(at: 2)
        let v2 = footerVelocity(at: 5)
        guard (f0 >= 0x10) || (f3 >= 0x10) || (v1 > 0) || (v2 > 0) else { return nil }
        let code = (f0 >= 0x10) ? f0 : f3
        return PreviewLayer(
            motion: colors.contains(.off) ? .chase : .flow,
            colors: colors,
            speed: max(24, min(90, 24 + max(v1, v2) / 2)),
            direction: ((code & 0x04) != 0) ? 1 : 5,
            isReversed: ((code & 0x02) != 0) || (f0 == 0x02) || (f3 == 0x02)
        )
    }

    private func footerVelocity(at index: Int) -> Int {
        guard footer.count > index else { return 0 }
        let raw = Int(footer[index])
        return ((raw != 0x80) && (raw != 0)) ? abs(raw - 0x80) : 0
    }

    private var scatterLayer: PreviewLayer? {
        let mode = (header.count > 1) ? header[1] : 0
        guard (header.first ?? 0) == 0, (mode == 0x02) || (mode == 0x03) else { return nil }
        let rawDensity = (header.count > 2) ? Int(header[2]) : 120
        let density = max(0.14, min(0.88, Double(rawDensity) / 255))
        return PreviewLayer(
            motion: (density < 0.26) ? .sparkle : .twinkle,
            colors: colors,
            speed: 44,
            density: density
        )
    }

    private func ambientLayer(at index: Int) -> PreviewLayer {
        let maxBright = (header.count > 6) ? Int(header[6]) : 255
        let minBright = (header.count > 7) ? Int(header[7]) : 255
        let pulse = (header.count > 9) ? (Int(header[8]) << 8 | Int(header[9])) : 0
        if pulse >= 0x0380 {
            return PreviewLayer(motion: .flame, colors: colors, speed: 62, direction: 1)
        }
        let isDimming = (maxBright - minBright) > 20
        let isPulsing = (header.count > 4) && (header[4] != 0) && (pulse > 0)
        if isDimming || isPulsing {
            return PreviewLayer(motion: .breathe, colors: colors, speed: 36)
        }
        let hasGradient = (Set(colors.filter(\.isLit)).count > 1) && (index > 0)
        return PreviewLayer(motion: hasGradient ? .flow : .still, colors: colors)
    }
}

nonisolated private struct Type5Block {
    let effect: UInt8
    let offsets: [Int]
    let speedOffset: Int
    let directionOffset: Int?
    let directionRange: ClosedRange<Int>?
    let layer: PreviewLayer

    init?(_ raw: [UInt8], range: Range<Int>) {
        let base = range.lowerBound
        let effect = raw[base]
        guard let spec = Self.layout(for: effect) else { return nil }
        let countPos = base + spec.header
        guard countPos < range.upperBound else { return nil }
        let count = Int(raw[countPos])
        guard countPos + 1 + count * 3 == range.upperBound else { return nil }
        self.effect = effect
        self.offsets = (0..<count).map { countPos + 1 + $0 * 3 }
        self.speedOffset = base + spec.speed
        self.directionOffset = spec.direction.map { base + $0 }
        self.directionRange = spec.range
        self.layer = Self.decodeLayer(
            effect: effect,
            header: Array(raw[base..<countPos]),
            colors: offsets.map { RGB(bytes: raw, at: $0) },
            speed: max(1, min(100, Int(raw[speedOffset]))),
            direction: directionOffset.map { Int(raw[$0]) },
            isReversed: spec.reverse.map { raw[base + $0] != 0 } ?? false
        )
    }

    private static func layout(
        for effect: UInt8
    ) -> (header: Int, speed: Int, reverse: Int?, direction: Int?, range: ClosedRange<Int>?)? {
        switch effect {
        case 0x01: (7, 3, 4, 2, 1...10)
        case 0x02: (8, 3, 4, 2, 1...10)
        case 0x03: (4, 3, nil, 2, 1...6)
        case 0x04: (5, 2, nil, 1, 1...10)
        case 0x05, 0x09: (10, 3, 4, nil, nil)
        case 0x06: (10, 2, 3, 1, 1...8)
        case 0x07: (10, 2, nil, nil, nil)
        case 0x08: (11, 3, 4, nil, nil)
        case 0x0a: (7, 1, nil, nil, nil)
        case 0x0e: (9, 2, 8, nil, nil)
        case 0x0f: (6, 2, nil, nil, nil)
        case 0x10, 0x12: (4, 2, nil, nil, nil)
        case 0x11: (3, 2, nil, nil, nil)
        default: nil
        }
    }

    private static func decodeLayer(
        effect: UInt8, header: [UInt8], colors: [RGB], speed: Int, direction: Int?, isReversed: Bool
    ) -> PreviewLayer {
        let sub = (header.count > 1) ? header[1] : 0
        switch effect {
        case 0x01:
            return PreviewLayer(
                motion: .flow,
                colors: colors,
                speed: speed,
                direction: direction ?? 5,
                isReversed: isReversed
            )
        case 0x02, 0x03:
            let slots = (Set(colors).count == 1) ? [colors[0], .off] : colors
            return PreviewLayer(
                motion: .chase,
                colors: slots,
                speed: speed,
                direction: direction ?? 5,
                isReversed: isReversed
            )
        case 0x04:
            let style = direction ?? 10
            let motion: PreviewLayer.Motion = ((style <= 3) || (style == 7)) ? .wave : .flame
            return PreviewLayer(motion: motion, colors: colors, speed: speed, direction: 1)
        case 0x05 where (sub == 0x03) || (sub == 0x04):
            return PreviewLayer(
                motion: .flow,
                colors: (sub == 0x04) ? colors + [.off] : colors,
                speed: speed,
                direction: (sub == 0x03) ? 1 : 2
            )
        case 0x05, 0x08, 0x12:
            let sectors = (effect == 0x08) ? max(2, min(8, Int(sub))) : 5
            return PreviewLayer(
                motion: .swirl,
                colors: colors,
                speed: speed,
                direction: sectors,
                isReversed: isReversed
            )
        default:
            return decodeSpecialLayer(
                effect: effect,
                sub: sub,
                header: header,
                colors: colors,
                speed: speed,
                isReversed: isReversed
            )
        }
    }

    private static func decodeSpecialLayer(
        effect: UInt8, sub: UInt8, header: [UInt8], colors: [RGB], speed: Int, isReversed: Bool
    ) -> PreviewLayer {
        switch effect {
        case 0x06, 0x0f:
            return PreviewLayer(
                motion: .wave, colors: colors, speed: speed, direction: 9, isReversed: isReversed
            )
        case 0x07:
            return PreviewLayer(motion: .fireworks, colors: colors, speed: speed)
        case 0x09:
            let dir = (sub >= 0x09) ? 3 : ((sub == 0x07) ? 7 : 2)
            return PreviewLayer(
                motion: (sub >= 0x09) ? .wave : .meteor,
                colors: colors,
                speed: speed,
                direction: dir,
                isReversed: isReversed
            )
        case 0x0a:
            let raw = (header.count > 6) ? Int(header[6]) : 40
            let density = 0.14 + Double(max(1, min(100, raw))) / 100 * 0.50
            return PreviewLayer(motion: .sparkle, colors: colors, speed: speed, density: density)
        case 0x0e:
            let isFlipped = (header.count > 7) && (header[7] == 0x03)
            return PreviewLayer(
                motion: .wave,
                colors: colors,
                speed: speed,
                direction: 5,
                isReversed: isReversed || isFlipped
            )
        case 0x10:
            return PreviewLayer(motion: .chase, colors: colors, speed: speed, direction: 3)
        case 0x11:
            return PreviewLayer(motion: .waterfall, colors: colors, speed: speed, direction: 2)
        default:
            return PreviewLayer(motion: .flow, colors: colors, speed: speed)
        }
    }
}

nonisolated extension RGB {
    fileprivate init(bytes: [UInt8], at offset: Int) {
        self.init(bytes[offset], bytes[offset + 1], bytes[offset + 2])
    }
}
