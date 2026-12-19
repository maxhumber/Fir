import Foundation
import simd

nonisolated enum Triangulation {
    private static let maxMiss = 0.05
    private static let maxGuessMiss = 0.25
    private static let minimumMeasured = 20

    static func points(from sightings: [Sighting]) -> [SIMD3<Double>]? {
        var rays: [Int: [Ray]] = [:]
        for sighting in sightings {
            for spot in sighting.spots {
                rays[spot.bulb, default: []].append(sighting.ray(through: spot.pixel))
            }
        }
        let measured = rays.compactMapValues(measure)
        guard measured.count >= minimumMeasured else { return nil }
        let placed = fillUnmeasured(measured, rays: rays)
        let cone = Cone(fitting: measured)
        return (0..<TreeMap.bulbCount).map { cone?.wrap(placed, at: $0) ?? along(placed, at: $0) }
    }

    static func intersection(_ rays: [Ray]) -> SIMD3<Double>? {
        var a = simd_double3x3()
        var b = SIMD3<Double>.zero
        for ray in rays {
            let d = ray.direction
            let proj =
                matrix_identity_double3x3 - simd_double3x3(rows: [d * d.x, d * d.y, d * d.z])
            a += proj
            b += proj * ray.origin
        }
        guard rays.count >= 2, abs(a.determinant) > 1e-9 else { return nil }
        return a.inverse * b
    }

    private static func measure(_ rays: [Ray]) -> SIMD3<Double>? {
        guard let point = intersection(rays) else { return nil }
        let misses = rays.map { simd_distance(point, closestPoint(on: $0, to: point)) }
        let isInFront = rays.allSatisfy { simd_dot(point - $0.origin, $0.direction) > 0 }
        let isClose = ((misses.max() ?? .infinity) <= maxMiss)
        return (isInFront && isClose) ? point : nil
    }

    private static func fillUnmeasured(
        _ measured: [Int: SIMD3<Double>], rays: [Int: [Ray]]
    ) -> [Int: SIMD3<Double>] {
        var placed = measured
        for (bulb, bulbRays) in rays where measured[bulb] == nil {
            let guess = along(measured, at: bulb)
            let point = closestPoint(on: bulbRays[0], to: guess)
            if simd_distance(point, guess) <= maxGuessMiss {
                placed[bulb] = point
            }
        }
        return placed
    }

    private static func closestPoint(on ray: Ray, to point: SIMD3<Double>) -> SIMD3<Double> {
        ray.origin + max(0, simd_dot(point - ray.origin, ray.direction)) * ray.direction
    }

    private static func along(_ placed: [Int: SIMD3<Double>], at bulb: Int) -> SIMD3<Double> {
        if let point = placed[bulb] { return point }
        let low = placed.keys.filter { $0 < bulb }.max()
        let high = placed.keys.filter { $0 > bulb }.min()
        if let low, let high {
            let t = Double(bulb - low) / Double(high - low)
            return simd_mix(placed[low] ?? .zero, placed[high] ?? .zero, SIMD3(repeating: t))
        }
        return low.flatMap { placed[$0] } ?? high.flatMap { placed[$0] } ?? .zero
    }
}
