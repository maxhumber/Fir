import Foundation

nonisolated extension LightScene {
    static let originals: [LightScene] = type2Originals + subtleOriginals + classicOriginals

    private static let category = "Fir Originals"

    private static let type2Originals: [LightScene] = [
        type2(
            "fir-candlelit-pine", "Candlelit Pine", code: 12348,
            [
                canvas([0x0b4a10, 0x165e18], brightness: 148),
                swell([0xff9e2c, 0xffc266, 0xffe6ad], density: 88, rate: 0xce, group: 0x19),
                swell([0xfff6e0], density: 36, rate: 0xa8, group: 0x0c, tail: 1),
            ]),
        type2(
            "fir-heirloom-c9", "Heirloom C9", code: 12401,
            [
                canvas([0x0a3d0e, 0x145216], brightness: 136),
                swell([0xe01e2b, 0xff9a24, 0xfff0c8], density: 92, rate: 0xd4, group: 0x16),
                swell(
                    [0x1c5cff, 0x1e8c24, 0xffb84d], density: 82, rate: 0xb8, group: 0x14, tail: 1),
            ]),
        type2(
            "fir-brownout", "Brownout", code: 12401,
            [
                canvas([0x9c2116, 0xa65a0d, 0x164c25, 0x243776, 0xba894a], brightness: 112),
                swell([0xf43824, 0xffbd50, 0x36a45b], density: 136, rate: 0xd4, group: 0x0c),
                swell([0x486be5, 0xffda9c], density: 94, rate: 0xb2, group: 0x16, tail: 1),
            ]),
        type2(
            "fir-embers", "Embers", code: 12348,
            [
                canvas([0x480400], brightness: 80),
                swell([0xc01a02, 0xff5006], density: 68, rate: 0xce, group: 0x19),
            ]),
        type2(
            "fir-advent", "Advent", code: 12348,
            [
                canvas([0x360962, 0x561474], brightness: 132),
                swell([0xff6896, 0xb62573], density: 74, rate: 0xd4, group: 0x16),
                swell([0xffc673], density: 28, rate: 0xa8, group: 0x0c, tail: 1),
            ]),
        type2(
            "fir-silent-night", "Silent Night", code: 12348,
            [
                canvas([0x081848, 0x122b6e], brightness: 124),
                swell([0xfff2d6, 0xbcdfff], density: 74, rate: 0xc4, group: 0x14),
                swell([0xffffff, 0xffe4a8], density: 34, rate: 0x9c, group: 0x0a, tail: 1),
            ]),
        type2(
            "fir-snowglobe", "Snowglobe", code: 12850,
            [
                canvas([0x183464, 0x2c528c], brightness: 144),
                swell([0xffffff, 0xd8ecff], density: 90, rate: 0xd2, group: 0x19),
                swell([0xf2f8ff, 0xffeccf], density: 76, rate: 0xb4, group: 0x12),
                swell([0xffffff], density: 36, rate: 0x98, group: 0x0a),
            ]),
    ]

    private static let subtleOriginals: [LightScene] = [
        composite(
            "fir-black-ice", "Black Ice",
            [
                flow([0x020414, 0x08183c, 0x03091f], speed: 42, direction: 3),
                sparkle([0xc6ecff, 0xffffff], speed: 92, density: 2),
            ]),
        composite(
            "fir-champagne-snow", "Champagne Snow", code: 20385,
            [
                waterfall([0xffe6bd, 0xffefd8, 0xffdda2], speed: 44),
                sparkle([0xffac36], speed: 38, density: 4),
            ]),
        composite(
            "fir-tinsel", "Tinsel", code: 18235,
            [
                wisp([0x04331b, 0x106339, 0x073b26], speed: 48),
                wisp([0x0a4226, 0xdce9ff, 0x0a4226], speed: 56, length: 0x0e, reversed: 1),
            ]),
        single(
            "fir-nutcracker", "Nutcracker", code: 18204,
            chase([0x901129, 0x0c592c, 0xce8a31, 0xffefd2], speed: 46, direction: 1)
        ),
        composite(
            "fir-first-snow", "First Snow", code: 20385,
            [
                waterfall([0xfffaf0, 0xc8e6ff, 0x102848, 0xe8f4ff, 0x0c2038], speed: 48),
                sparkle([0xffffff, 0xdceeff], density: 4),
            ]),
        composite(
            "fir-stained-glass", "Stained Glass", code: 20391,
            [
                block(
                    [0x10, 0x03, 46, 0x00],
                    [0xc81428, 0x146e24, 0x1c48c8, 0xffa630, 0x6e1e8c, 0xffe4a8])
            ]),
        single(
            "fir-winter-dawn", "Winter Dawn", code: 18190,
            horizon([0x10245c, 0x4a286e, 0xc84b6e, 0xff9a52, 0xffe29a], speed: 64, isRising: true)
        ),
        composite(
            "fir-blue-hour", "Blue Hour", code: 18235,
            [
                horizon([0x142c6e, 0x284b8c, 0x1a2248, 0x0c1636], speed: 62, isRising: false),
                wisp([0x0c1636, 0xffb44c, 0xffe4a8], speed: 58),
            ]),
        composite(
            "fir-bethlehem-star", "Bethlehem Star", code: 18238,
            [
                block(
                    [0x08, 8, 0x03, 56, 0, 1, 5, 0, 0, 0, 0],
                    [0xffc45c, 0xfff4d8, 0x1c1208, 0xffa838, 0x1c1208]),
                sparkle([0xfff4d8, 0xffeab8], density: 2),
            ]),
        composite(
            "fir-holly-and-ivy", "Holly & Ivy", code: 20389,
            [
                ocean([0x0d5412, 0x1e7818], speed: 50, reversed: 1),
                ocean([0x08380a, 0x145214], speed: 42, isFlipped: true),
                sparkle([0xd91424, 0xfff0d4], density: 5),
            ]),
        composite(
            "fir-sugar-plum", "Sugar Plum", code: 18242,
            [
                flow(
                    [0x4a1259, 0x9e2a6b, 0x240a30], speed: 68, direction: 5, style: 0x06,
                    smoothness: 0),
                flow(
                    [0xd47a9e, 0xffe0a8, 0x240a30], speed: 54, direction: 7, reversed: 1,
                    style: 0x06, smoothness: 0),
            ]),
        composite(
            "fir-mistletoe", "Mistletoe", code: 18193,
            [
                ripple([0x1e6b34, 0x0a2912, 0x6ec48c, 0x0a2912], speed: 64, direction: 5),
                ripple(
                    [0x0a2912, 0xe8fff0, 0x0a2912, 0x2e8c4a], speed: 52, direction: 7, reversed: 1),
            ]),
        composite(
            "fir-lantern-walk", "Lantern Walk", code: 18235,
            [
                wisp([0x0a240e, 0xff9c2a, 0xffd88a], speed: 58, length: 0x18),
                wisp([0x0a240e, 0xe06818, 0xfff0c8], speed: 46, length: 0x0f, reversed: 1),
                sparkle([0xfff0d4, 0xffe8b8], density: 2),
            ]),
        composite(
            "fir-cathedral", "Cathedral", code: 18240,
            [
                flow(
                    [0x9e1024, 0x16389e, 0x180a24], speed: 68, direction: 9, reversed: 1,
                    style: 0x01, smoothness: 0x5a),
                flow(
                    [0xffa834, 0x125e24, 0x180a24], speed: 54, direction: 10, style: 0x06,
                    smoothness: 0),
            ]),
        composite(
            "fir-spiced-orange", "Spiced Orange", code: 18237,
            [
                breeze([0xc83208, 0xff8c24, 0x144d14, 0x260c04], speed: 66, length: 0x17),
                breeze(
                    [0xffba52, 0x7a1c08, 0x144d14], speed: 54, length: 0x18, tail: 0x04, hold: 0x1e),
            ]),
    ]

    private static let classicOriginals: [LightScene] = [
        composite(
            "fir-snowy-evergreen", "Snowy Evergreen",
            [
                flow([0x1c7a12, 0x0d540a, 0x2b8f18], speed: 68, direction: 5),
                sparkle([0xffffff, 0xd8f0ff], density: 10),
            ]),
        composite(
            "fir-champagne", "Champagne", code: 18218,
            [
                flame([0xffb84d, 0xff8c1a, 0xffe2a8], speed: 68, direction: 1),
                sparkle([0xfff6e0, 0xfff0cc], density: 12),
            ]),
        composite(
            "fir-aurora-stars", "Aurora Stars",
            [
                flow(
                    [0x08ffaa, 0x0064ff, 0x7600ff, 0x9f67ff], speed: 70, direction: 9, reversed: 1),
                sparkle([0xffffff, 0xfff3c4], density: 5),
            ]),
        composite(
            "fir-meteor-shower", "Meteor Shower", code: 18197,
            [
                ripple([0x081a52, 0x040d2e, 0x0e2e8a, 0x040d2e], speed: 66),
                meteor([0x000000, 0xffffff, 0x66d9ff], speed: 74),
                sparkle([0xffffff, 0xffe5a0], density: 3),
            ]),
        composite(
            "fir-fireplace-sparks", "Fireplace Sparks",
            [
                flame([0xd91e00, 0xff5500, 0x8f0d00], speed: 70, direction: 10),
                meteor([0x000000, 0xffaa22, 0xffcf5c], speed: 64, reversed: 1),
            ]),
        composite(
            "fir-peppermint-swirl", "Peppermint Swirl",
            [
                block(
                    [0x05, 0x05, 0x0d, 70, 1, 0x05, 0, 0, 0, 0],
                    [0xe60018, 0xfff8f2, 0x80dcff, 0xfff8f2]),
                sparkle([0xffffff, 0xd8f6ff], density: 8),
            ]),
        composite(
            "fir-midnight-fireworks", "Midnight Fireworks", code: 18217, blend: 0x01, flags: 0x02,
            [
                ripple([0x06103a, 0x040824, 0x1a0b4a, 0x040824], speed: 64),
                block(
                    [0x07, 0x03, 72, 0x01, 0x28, 0x05, 0, 0, 0, 0],
                    [0xffcc4d, 0xe84a7f, 0x80d8ff, 0xfff4dc]),
                sparkle([0xfff4dc, 0xffe8a3], density: 4),
            ]),
        composite(
            "fir-solstice", "Solstice", code: 20386, blend: 0x03,
            [
                chase([0xff5a1f, 0xffaa33], speed: 68, direction: 1),
                chase([0x1b2cc1, 0x6b21a8], speed: 68, direction: 3),
                sparkle([0xfff4dc, 0xffe4b5], density: 6),
            ]),
    ]
}

nonisolated extension LightScene {
    fileprivate static func block(_ head: [UInt8], _ hexes: [Int]) -> [UInt8] {
        SceneDraft.block(head, hexes.map(RGB.init))
    }

    fileprivate static func canvas(_ hexes: [Int], brightness: UInt8) -> [UInt8] {
        let head: [UInt8] = [
            0, 0, 0, 2, 0, 1, brightness, brightness, 0, 0x80, 0x14, 0x14, 3, 0xe5, 0x14,
        ]
        return block(head, hexes) + [0, 0, 0x80, 0, 0, 0x80, 0]
    }

    fileprivate static func swell(
        _ hexes: [Int], density: UInt8, rate: UInt8, group: UInt8, tail: UInt8 = 0
    ) -> [UInt8] {
        let head: [UInt8] = [
            0, 2, density, group, 0, 1, 0xd8, 0x18, 1, rate, 0x1e, 0x14, 2, 0, 0x14,
        ]
        return block(head, hexes) + [0, 0, 0x80, 0, 0, 0x80, tail]
    }

    fileprivate static func flow(
        _ hexes: [Int],
        speed: UInt8,
        direction: UInt8 = 5,
        reversed: UInt8 = 0,
        style: UInt8 = 0x03,
        smoothness: UInt8 = 0x48
    ) -> [UInt8] {
        SceneDraft.flowBlock(
            hexes.map(RGB.init),
            speed: speed,
            direction: direction,
            reversed: reversed,
            style: style,
            smoothness: smoothness
        )
    }

    fileprivate static func chase(_ hexes: [Int], speed: UInt8, direction: UInt8 = 5) -> [UInt8] {
        SceneDraft.chaseBlock(hexes.map(RGB.init), speed: speed, direction: direction)
    }

    fileprivate static func flame(_ hexes: [Int], speed: UInt8, direction: UInt8 = 10) -> [UInt8] {
        block([0x04, direction, speed, 0x01, 0x00], hexes)
    }

    fileprivate static func horizon(_ hexes: [Int], speed: UInt8, isRising: Bool) -> [UInt8] {
        block([0x05, isRising ? 3 : 4, 0x0e, speed, 1, isRising ? 4 : 3, 0, 0, 0, 0], hexes)
    }

    fileprivate static func ripple(
        _ hexes: [Int], speed: UInt8, direction: UInt8 = 4, reversed: UInt8 = 0
    ) -> [UInt8] {
        block([0x06, direction, speed, reversed, 0x1e, 0x05, 0, 0, 0, 0], hexes)
    }

    fileprivate static func meteor(_ hexes: [Int], speed: UInt8, reversed: UInt8 = 0) -> [UInt8] {
        block([0x09, 0x05, 0x0f, speed, reversed, 1, 2, 0, 0x64, 0], hexes)
    }

    fileprivate static func wisp(
        _ hexes: [Int], speed: UInt8, length: UInt8 = 0x18, reversed: UInt8 = 0
    ) -> [UInt8] {
        let spread: UInt8 = (length > 0x10) ? 5 : 4
        return block([0x09, 0x07, length, speed, reversed, 0, spread, 0x0f, 0x64, 0], hexes)
    }

    fileprivate static func breeze(
        _ hexes: [Int], speed: UInt8, length: UInt8, tail: UInt8 = 5, hold: UInt8 = 0x0f
    ) -> [UInt8] {
        block([0x09, 0x09, length, speed, 1, 0, tail, hold, 0x64, 0], hexes)
    }

    fileprivate static func sparkle(_ hexes: [Int], speed: UInt8 = 50, density: UInt8) -> [UInt8] {
        block([0x0a, speed, 0, 1, 0, 0, density], hexes)
    }

    fileprivate static func ocean(
        _ hexes: [Int], speed: UInt8, isFlipped: Bool = false, reversed: UInt8 = 0
    ) -> [UInt8] {
        let head: [UInt8] = [
            0x0e, 1, speed, 2, isFlipped ? 7 : 8, 1, isFlipped ? 0x10 : 0x0d,
            isFlipped ? 3 : 2, reversed,
        ]
        return block(head, hexes)
    }

    fileprivate static func waterfall(_ hexes: [Int], speed: UInt8) -> [UInt8] {
        block([0x11, 0x02, speed], hexes)
    }

    fileprivate static func single(
        _ id: String, _ name: String, code: Int, _ bytes: [UInt8]
    ) -> LightScene {
        let param = Data(SceneDraft.wrapSingle(bytes)).base64EncodedString()
        return LightScene(
            name: name, category: category, type: 5, code: code, param: param, customID: id
        )
    }

    fileprivate static func composite(
        _ id: String,
        _ name: String,
        code: Int = 18192,
        blend: UInt8 = 0x02,
        flags: UInt8 = 0x00,
        _ blocks: [[UInt8]]
    ) -> LightScene {
        let raw = SceneDraft.wrapComposite(blocks, blend: blend, flags: flags)
        let param = Data(raw).base64EncodedString()
        return LightScene(
            name: name, category: category, type: 5, code: code, param: param, customID: id
        )
    }

    fileprivate static func type2(
        _ id: String, _ name: String, code: Int, _ layers: [[UInt8]]
    ) -> LightScene {
        let encoded: [UInt8] = [UInt8(layers.count)] + layers.flatMap { [UInt8($0.count)] + $0 }
        let param = Data(encoded).base64EncodedString()
        return LightScene(
            name: name, category: category, type: 2, code: code, param: param, customID: id
        )
    }
}
