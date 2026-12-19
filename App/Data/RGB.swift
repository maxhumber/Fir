import Foundation

nonisolated struct RGB: Codable, Hashable, Sendable {
    var r: UInt8
    var g: UInt8
    var b: UInt8

    static let off = RGB(0x000000)
    static let barelyLit = RGB(0x010101)
    static let white = RGB(0xffffff)
    static let warmWhite = RGB(0xffc98a)
    static let red = RGB(0xff0000)

    init(_ r: UInt8, _ g: UInt8, _ b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(_ hex: Int) {
        self.r = UInt8((hex >> 16) & 0xff)
        self.g = UInt8((hex >> 8) & 0xff)
        self.b = UInt8(hex & 0xff)
    }

    var bytes: [UInt8] {
        [r, g, b]
    }

    var isLit: Bool {
        (r != 0) || (g != 0) || (b != 0)
    }

    var clampedNonZero: RGB {
        isLit ? self : .barelyLit
    }

    func mixed(with other: RGB, amount: Double) -> RGB {
        let t = min(1, max(0, amount))
        let nextR = Double(r) + (Double(other.r) - Double(r)) * t
        let nextG = Double(g) + (Double(other.g) - Double(g)) * t
        let nextB = Double(b) + (Double(other.b) - Double(b)) * t
        return RGB(UInt8(nextR.rounded()), UInt8(nextG.rounded()), UInt8(nextB.rounded()))
    }
}
