import Foundation
import OSLog
import simd

nonisolated struct Footage: Sendable {
    let width: Int
    let height: Int
    let intrinsics: simd_float3x3
    var frames: [Frame] = []
    var steps: [Double] = []

    private static let defaultDelay = 0.3
    private static let jitterMargin = 0.12
    private static let minContrast = 30
    private static let peakRadius = 2
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "fir", category: "scan"
    )

    @concurrent
    func decoded() async throws -> Sighting {
        guard steps.count == BlinkCode.stepCount else { throw DecodeError.incomplete }
        let delay = syncDelay()
        let reference = try referenceFrame(delay: delay)
        let images = try await warpedMedians(delay: delay, reference: reference)
        let found = spots(in: images)
        Self.logger.notice(
            "frames \(self.frames.count), delay \(delay), spots \(found.count)"
        )
        return Sighting(intrinsics: intrinsics, pose: reference.pose, spots: found)
    }

    private func syncDelay() -> Double {
        let on = steps[1]
        let settled = steps[0] + Self.defaultDelay
        let before = frames.filter { ($0.time >= settled) && ($0.time < on) }
        let after = frames.filter { ($0.time >= on) && ($0.time < on + BlinkCode.dwell) }
        let peak = after.map(\.brightness).max()
        guard !before.isEmpty, let high = peak else { return Self.defaultDelay }
        let low = before.map(\.brightness).reduce(0, +) / Double(before.count)
        let lit = after.first { $0.brightness > (low + high) / 2 }
        return lit.map { min(BlinkCode.dwell / 2, $0.time - on) } ?? Self.defaultDelay
    }

    private func frames(during index: Int, delay: Double) -> [Frame] {
        let start = steps[index] + delay + Self.jitterMargin
        let end = steps[index] + BlinkCode.dwell
        return frames.filter { ($0.time >= start) && ($0.time < end) }
    }

    private func referenceFrame(delay: Double) throws -> Frame {
        let window = frames(during: 1, delay: delay)
        let middle = window.dropFirst(window.count / 2).first
        guard let middle else { throw DecodeError.incomplete }
        return middle
    }

    private func warpedMedians(delay: Double, reference: Frame) async throws -> [[UInt8]] {
        let count = steps.count
        return try await withThrowingTaskGroup(of: (Int, [UInt8]).self) { group in
            for index in 0..<count {
                let window = frames(during: index, delay: delay)
                group.addTask {
                    try Task.checkCancellation()
                    return (index, Self.medianImage(of: window, from: reference, footage: self))
                }
            }
            var ordered = Array(repeating: [UInt8](), count: count)
            for try await (index, image) in group { ordered[index] = image }
            return ordered
        }
    }

    private static func medianImage(
        of window: [Frame], from reference: Frame, footage: Footage
    ) -> [UInt8] {
        let warps = window.map { Warp(from: reference.pose, to: $0.pose, footage: footage) }
        var image = [UInt8](repeating: 0, count: footage.width * footage.height)
        var samples: [UInt8] = []
        samples.reserveCapacity(window.count)
        for v in 0..<footage.height {
            for u in 0..<footage.width {
                if let median = pixelMedian(
                    u: u, v: v, window: window, warps: warps, into: &samples
                ) {
                    image[v * footage.width + u] = median
                }
            }
        }
        return image
    }

    // In-place insertion sort avoids 900k+ heap allocations across the 12 blink steps.
    private static func pixelMedian(
        u: Int, v: Int, window: [Frame], warps: [Warp], into samples: inout [UInt8]
    ) -> UInt8? {
        samples.removeAll(keepingCapacity: true)
        for index in window.indices {
            if let pixel = warps[index].index(u, v) {
                samples.append(window[index].luma[pixel])
            }
        }
        guard !samples.isEmpty else { return nil }
        for i in 1..<samples.count {
            let value = samples[i]
            var j = i - 1
            while j >= 0, samples[j] > value {
                samples[j + 1] = samples[j]
                j -= 1
            }
            samples[j + 1] = value
        }
        return samples[samples.count / 2]
    }

    private func spots(in images: [[UInt8]]) -> [Sighting.Spot] {
        let background = images.first.map(brightestNearby) ?? []
        let contrast = zip(images[1], background).map { Int($0) - Int($1) }
        let weights = contrast.map { max(0, $0) }
        var largest: [Int: Sighting.Spot] = [:]
        for peak in contrast.indices
        where (contrast[peak] >= Self.minContrast) && isPeak(peak, in: contrast) {
            let blob = neighborhood(of: peak, radius: Self.peakRadius)
            guard let bulb = Self.bulb(of: blob, in: images) else { continue }
            let pixel = centroid(of: neighborhood(of: peak, radius: 1), weights: weights)
            let spot = Sighting.Spot(bulb: bulb, pixel: pixel, size: contrast[peak])
            if spot.size > (largest[bulb]?.size ?? 0) {
                largest[bulb] = spot
            }
        }
        return largest.values.sorted { $0.bulb < $1.bulb }
    }

    private func isPeak(_ index: Int, in contrast: [Int]) -> Bool {
        !neighborhood(of: index, radius: Self.peakRadius).contains { other in
            let isBrighter = (contrast[other] > contrast[index])
            let isTiedEarlier = (contrast[other] == contrast[index]) && (other < index)
            return isBrighter || isTiedEarlier
        }
    }

    private func brightestNearby(_ image: [UInt8]) -> [UInt8] {
        image.indices.map { neighborhood(of: $0, radius: 1).map { image[$0] }.max() ?? image[$0] }
    }

    private func neighborhood(of index: Int, radius r: Int) -> [Int] {
        let x = index % width
        let y = index / width
        var result: [Int] = []
        for row in max(0, y - r)...min(height - 1, y + r) {
            for col in max(0, x - r)...min(width - 1, x + r) {
                result.append(row * width + col)
            }
        }
        return result
    }

    private func centroid(of pixels: [Int], weights: [Int]) -> SIMD2<Float> {
        var sum = SIMD2<Float>.zero
        var total: Float = 0
        for index in pixels {
            let weight = Float(weights[index])
            sum += weight * SIMD2(Float(index % width), Float(index / width))
            total += weight
        }
        return sum / max(total, 1)
    }

    private static func bulb(of blob: [Int], in images: [[UInt8]]) -> Int? {
        let light = images.map { image in blob.map { Int(image[$0]) }.max() ?? 0 }
        guard light[0] * 2 < light[1] else { return nil }
        let middle = (light[0] + light[1]) / 2
        let needed = (light[1] - light[0]) / 8
        var code = 0
        for bit in 0..<BlinkCode.bitCount {
            let diff = light[2 + bit] - middle
            guard abs(diff) >= needed else { return nil }
            if diff > 0 { code |= 1 << bit }
        }
        return BlinkCode.bulb(of: code)
    }

    struct Frame: Sendable {
        let luma: [UInt8]
        let time: Double
        let pose: simd_float4x4

        var brightness: Double {
            var sum = 0
            for index in stride(from: 0, to: luma.count, by: 3) { sum += Int(luma[index]) }
            return Double(sum) / Double(max(1, luma.count / 3))
        }
    }

    private struct Warp: Sendable {
        let width: Int
        let height: Int
        let focal: SIMD2<Float>
        let center: SIMD2<Float>
        let du: SIMD3<Float>
        let dv: SIMD3<Float>
        let base: SIMD3<Float>

        init(from reference: simd_float4x4, to pose: simd_float4x4, footage: Footage) {
            let k = footage.intrinsics
            let refRot = Self.rotation(of: reference)
            let poseRot = Self.rotation(of: pose)
            let rot = poseRot.transpose * refRot
            let shift = poseRot.transpose * (Self.origin(of: reference) - Self.origin(of: pose))
            let d: Float = 2
            self.width = footage.width
            self.height = footage.height
            self.focal = SIMD2(k.columns.0.x, k.columns.1.y)
            self.center = SIMD2(k.columns.2.x, k.columns.2.y)
            self.du = rot * SIMD3(d / focal.x, 0, 0)
            self.dv = rot * SIMD3(0, -d / focal.y, 0)
            self.base = rot * SIMD3(-d * center.x / focal.x, d * center.y / focal.y, -d) + shift
        }

        func index(_ u: Int, _ v: Int) -> Int? {
            let p = base + Float(u) * du + Float(v) * dv
            guard p.z < 0 else { return nil }
            let x = Int((focal.x * p.x / -p.z + center.x).rounded())
            let y = Int((focal.y * p.y / p.z + center.y).rounded())
            guard (0..<width).contains(x), (0..<height).contains(y) else { return nil }
            return y * width + x
        }

        private static func rotation(of m: simd_float4x4) -> simd_float3x3 {
            simd_float3x3(
                SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
                SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z)
            )
        }

        private static func origin(of m: simd_float4x4) -> SIMD3<Float> {
            SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        }
    }

    enum DecodeError: LocalizedError {
        case incomplete

        var errorDescription: String? {
            "Scan cut short. Try again."
        }
    }
}
