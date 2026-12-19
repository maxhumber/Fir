import Foundation
import simd

nonisolated struct Picture: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var name: String
    var colors: [RGB]
    var pattern = Pattern.mix
    var motion = Motion.still
    var speed = 50
    static let maxColors = 5

    func bulbColors(on points: [SIMD3<Float>]) -> [RGB] {
        guard !colors.isEmpty else { return Array(repeating: .off, count: points.count) }
        return points.indices.map { color(at: $0, point: points[$0], total: points.count) }
    }

    func color(at index: Int, point: SIMD3<Float>?, total: Int) -> RGB {
        let palette = colors.isEmpty ? [.white] : colors
        return palette[slot(at: index, point: point, total: total, count: palette.count)]
    }

    private func slot(at index: Int, point: SIMD3<Float>?, total: Int, count: Int) -> Int {
        switch pattern {
        case .mix:
            return index % count
        case .scatter:
            return Int((UInt32(index) &* 2_654_435_761) >> 16) % count
        case .bands:
            let y = point.map { Double(max(0, $0.y)) } ?? Double(index) / Double(max(1, total))
            return Int(y * Double(count * 2)) % count
        case .spiral:
            guard let point else { return index % count }
            let turn = (atan2(point.z, point.x) / (2 * .pi) + 0.5 + point.y * 2) * Float(count)
            return Int(turn.rounded(.down)) % count
        }
    }

    nonisolated enum Pattern: String, Codable, CaseIterable, Sendable {
        case mix = "Mix"
        case scatter = "Scatter"
        case bands = "Bands"
        case spiral = "Spiral"
    }

    nonisolated enum Motion: String, Codable, CaseIterable, Sendable {
        case still = "Still"
        case twinkle = "Twinkle"
        case breathe = "Breathe"
        case fade = "Fade"
    }
}

nonisolated extension Picture {
    static let preview = Picture(
        name: "Candy Cane",
        colors: [RGB(0xf2293a), .white],
        pattern: .spiral,
        motion: .twinkle,
        speed: 20
    )
}
