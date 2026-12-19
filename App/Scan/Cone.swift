import Foundation
import simd

nonisolated struct Cone: Sendable {
    let axis: SIMD2<Double>
    let intercept: Double
    let slope: Double
    let turnPerBulb: Double

    init?(fitting measured: [Int: SIMD3<Double>]) {
        let points = Array(measured.values)
        guard points.count >= 3, var axis = Self.axis(through: points) else { return nil }
        var line = Self.radiusLine(points, axis: axis)
        for _ in 0..<30 {
            guard let current = line else { return nil }
            axis = Self.refined(axis, points: points, line: current)
            line = Self.radiusLine(points, axis: axis)
        }
        guard let line else { return nil }
        self.axis = axis
        self.intercept = line.intercept
        self.slope = line.slope
        self.turnPerBulb = Self.turnPerBulb(measured, axis: axis)
    }

    func wrap(_ placed: [Int: SIMD3<Double>], at bulb: Int) -> SIMD3<Double>? {
        if let point = placed[bulb] { return point }
        let low = placed.keys.filter { $0 < bulb }.max()
        let high = placed.keys.filter { $0 > bulb }.min()
        guard let low, let high, let start = placed[low], let end = placed[high] else { return nil }
        let span = Double(high - low)
        let t = Double(bulb - low) / span
        let direct = remainder(angle(of: end) - angle(of: start), 2 * .pi)
        let laps = ((turnPerBulb * span - direct) / (2 * .pi)).rounded()
        let theta = angle(of: start) + t * (direct + laps * 2 * .pi)
        let y = start.y + t * (end.y - start.y)
        let r = max(0, intercept + slope * y)
        return SIMD3(axis.x + r * cos(theta), y, axis.y + r * sin(theta))
    }

    private func angle(of point: SIMD3<Double>) -> Double {
        atan2(point.z - axis.y, point.x - axis.x)
    }

    private static func axis(through points: [SIMD3<Double>]) -> SIMD2<Double>? {
        var normal = simd_double3x3()
        var target = SIMD3<Double>.zero
        for p in points {
            let row = SIMD3(p.x, p.z, 1)
            normal += simd_double3x3(rows: [row * row.x, row * row.y, row * row.z])
            target -= row * (p.x * p.x + p.z * p.z)
        }
        guard abs(normal.determinant) > 1e-12 else { return nil }
        let solved = normal.inverse * target
        return SIMD2(-solved.x / 2, -solved.y / 2)
    }

    private static func radiusLine(
        _ points: [SIMD3<Double>], axis: SIMD2<Double>
    ) -> (intercept: Double, slope: Double)? {
        let samples = points.map { SIMD2($0.y, simd_distance(SIMD2($0.x, $0.z), axis)) }
        let mean = samples.reduce(.zero, +) / Double(samples.count)
        let spread = samples.map { ($0.x - mean.x) * ($0.x - mean.x) }.reduce(0, +)
        guard spread > 1e-12 else { return nil }
        let slope = samples.map { ($0.x - mean.x) * ($0.y - mean.y) }.reduce(0, +) / spread
        return (mean.y - slope * mean.x, slope)
    }

    private static func refined(
        _ axis: SIMD2<Double>, points: [SIMD3<Double>], line: (intercept: Double, slope: Double)
    ) -> SIMD2<Double> {
        var normal = simd_double2x2()
        var gradient = SIMD2<Double>.zero
        for p in points {
            let offset = SIMD2(p.x, p.z) - axis
            let dist = max(simd_length(offset), 1e-9)
            let slope = -offset / dist
            normal += simd_double2x2(rows: [slope * slope.x, slope * slope.y])
            gradient += slope * (dist - (line.intercept + line.slope * p.y))
        }
        return (abs(normal.determinant) > 1e-12) ? axis - normal.inverse * gradient : axis
    }

    private static func turnPerBulb(
        _ measured: [Int: SIMD3<Double>], axis: SIMD2<Double>
    ) -> Double {
        let bulbs = measured.keys.sorted()
        let turns = zip(bulbs, bulbs.dropFirst()).compactMap { low, high -> Double? in
            guard high - low <= 3, let a = measured[low], let b = measured[high] else { return nil }
            let delta = atan2(b.z - axis.y, b.x - axis.x) - atan2(a.z - axis.y, a.x - axis.x)
            return remainder(delta, 2 * .pi) / Double(high - low)
        }
        let sorted = turns.sorted()
        return sorted.indices.contains(sorted.count / 2) ? sorted[sorted.count / 2] : 0
    }
}
