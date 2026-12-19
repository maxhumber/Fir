import Foundation

nonisolated struct Palette: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let colors: [RGB]

    static let all: [Palette] = [
        Palette("Candy Cane", 0xff0000, 0xffffff),
        Palette("Holly", 0xd90b1c, 0x0f7a1e),
        Palette("Frost", 0xffffff, 0x0066ff),
        Palette("Firelight", 0xff1800, 0xffcc00),
        Palette("Northern Lights", 0x08ffaa, 0x7600ff),
        Palette("Twilight", 0x0a1a6b, 0xff5ab4),
        Palette("Warm Gold", 0xffb84d, 0xff8c1a, 0xffe8b3),
        Palette("Classic", 0xff0000, 0x1a8f14, 0x1a66ff, 0xffaa00, 0xd932b8),
        Palette("Evergreen", 0x147010, 0x0a4a08, 0xffffff),
        Palette("Mistletoe", 0x0f7a1e, 0xffffff, 0xd90b1c),
        Palette("Peppermint", 0xff1a3c, 0xffffff, 0x2bd96b),
        Palette("Crimson & Gold", 0xff0000, 0xffcc00, 0xff8800),
        Palette("Gingerbread", 0xd2691e, 0xff9a3c, 0xfff4e0),
        Palette("Winter Ice", 0xffffff, 0x70d6ff, 0x0066ff),
        Palette("Snowfall", 0xffffff, 0xc8e8ff, 0x9fb8ff),
        Palette("Midnight", 0x0a1a6b, 0x4b2aa8, 0xc0d8ff),
        Palette("Hanukkah", 0x0038b8, 0xffffff, 0x70a0ff),
        Palette("Sugar Plum", 0x8a1fb8, 0xff5ab4, 0xffd6f0),
        Palette("Frost & Berry", 0xff1a5e, 0xffffff, 0x66e0ff),
        Palette("Aurora", 0x08ffaa, 0x00b4ff, 0x7600ff),
        Palette("Embers", 0xff1800, 0xff5a00, 0xffaa00),
        Palette("Sunset", 0xff3d00, 0xff8a00, 0xd6247a, 0x5b1fa0),
        Palette("Tropical", 0xff5a5f, 0xffc400, 0x00c2a8),
        Palette("Rainbow", 0xff0000, 0xff7f00, 0xffff00, 0x00ff00, 0x0066ff, 0x8b00ff),
    ]

    static let solids: [Palette] = [
        Palette("Warm White", 0xffc98a),
        Palette("White", 0xffffff),
        Palette("Red", 0xff0000),
        Palette("Gold", 0xffb84d),
        Palette("Green", 0x1a8f14),
        Palette("Ice", 0x70d6ff),
        Palette("Blue", 0x1a66ff),
        Palette("Pink", 0xff1a5e),
        Palette("Purple", 0x7600ff),
    ]

    init(default colors: [RGB]) {
        self.id = "default"
        self.name = "Default"
        self.colors = colors
    }

    private init(_ name: String, _ hexColors: Int...) {
        self.id = name
        self.name = name
        self.colors = hexColors.map(RGB.init)
    }

    private init(id: String, name: String, colors: [RGB]) {
        self.id = id
        self.name = name
        self.colors = colors
    }

    private func gradient(count: Int) -> Palette {
        let shades = (0..<count).map { index in
            colors[0].mixed(with: colors[1], amount: Double(index) / Double(count - 1))
        }
        return Palette(id: id, name: name, colors: shades)
    }

    static func choices(count: ClosedRange<Int>) -> [Palette] {
        let builtIns = (count.upperBound == 1) ? solids : all
        let matches = builtIns.filter { count.contains($0.colors.count) }
        guard count.lowerBound >= 4 else { return matches }
        let pairs = all.filter { $0.colors.count == 2 }
        return matches + pairs.map { $0.gradient(count: count.lowerBound) }
    }
}
