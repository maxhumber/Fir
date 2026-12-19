import Foundation
import simd

nonisolated struct TreeMap: Codable, Equatable, Sendable {
    let bulbs: [SIMD3<Float>]
    static let bulbCount = 300

    init(bulbs: [SIMD3<Float>]) {
        self.bulbs = bulbs
    }

    init?(world: [SIMD3<Double>]) {
        let low = world.map(\.y).min() ?? 0
        let height = (world.map(\.y).max() ?? 0) - low
        guard height > 0 else { return nil }
        let middle = world.reduce(.zero, +) / Double(world.count)
        let origin = SIMD3(middle.x, low, middle.z)
        self.bulbs = world.map { SIMD3<Float>(($0 - origin) / height) }
    }
}

nonisolated extension TreeMap {
    static let standard: TreeMap = {
        let points = (0..<bulbCount).map { index -> SIMD3<Float> in
            let t = Float(index) / Float(bulbCount - 1)
            let angle = t * 16 * .pi
            let radius = 0.38 * (1 - t) + 0.02
            return SIMD3(radius * cos(angle), t, radius * sin(angle))
        }
        return TreeMap(bulbs: points)
    }()
}
