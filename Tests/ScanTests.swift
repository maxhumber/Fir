import Foundation
import Testing
import simd

@testable import Fir

@Test
func blinkCodeRoundTrip() {
    #expect(BlinkCode.colors(at: 0).allSatisfy { $0 == .barelyLit })
    #expect(BlinkCode.colors(at: 1).allSatisfy { $0 == .white })
    var codes = Set<Int>()
    for bulb in 0..<BlinkCode.bulbCount {
        var code = 0
        for bit in 0..<BlinkCode.bitCount where BlinkCode.isLit(bulb, at: 2 + bit) {
            code |= 1 << bit
        }
        #expect(BlinkCode.bulb(of: code) == bulb)
        for bit in 0..<BlinkCode.bitCount {
            #expect(BlinkCode.bulb(of: code ^ 1 << bit) == nil)
        }
        codes.insert(code)
    }
    #expect(codes.count == BlinkCode.bulbCount)
}

// Uneven gaps come from a real scan, where uploads took 0.2–0.6 s per step.
@Test(arguments: [
    (gaps: Array(repeating: BlinkCode.dwell, count: 11), lag: 0.1...0.4),
    (gaps: [0.84, 0.52, 0.81, 0.8, 0.8, 0.79, 0.81, 0.74, 0.8, 0.71, 1.01], lag: 0.05...0.15),
])
func footageDecode(timing: (gaps: [Double], lag: ClosedRange<Double>)) async throws {
    var dice = Dice(state: 7)
    let width = 160
    let height = 120
    let frameTime = 1.0 / 30
    let intrinsics = TestCamera.intrinsics(focal: 120, width: width, height: height)
    let bulbs = (0..<30).map { index -> (id: Int, point: SIMD3<Float>) in
        let u = Float(15 + index % 6 * 26)
        let v = Float(15 + index / 6 * 22)
        let point = SIMD3(2 * (u - 80) / 120, -2 * (v - 60) / 120, -2)
        return (index * 10 + 7, point)
    }
    var footage = Footage(width: width, height: height, intrinsics: intrinsics)
    var switches: [(time: Double, step: Int)] = []
    for step in 0..<BlinkCode.stepCount {
        let time = 0.5 + timing.gaps.prefix(step).reduce(0, +)
        let lag = Double.random(in: timing.lag, using: &dice)
        let jitter = Double(Int.random(in: -1...1, using: &dice)) * frameTime
        footage.steps.append(time)
        switches.append((time + lag + jitter, step))
    }
    let end = (footage.steps.last ?? 0) + BlinkCode.dwell + 0.5
    for time in stride(from: 0.3, to: end, by: frameTime) {
        let step = switches.last { $0.time <= time }?.step ?? 0
        footage.frames.append(
            synthFrame(
                at: time,
                step: step,
                bulbs: bulbs,
                width: width,
                height: height,
                intrinsics: intrinsics,
                dice: &dice
            )
        )
    }
    let sightings = try await footage.decoded()
    for bulb in bulbs {
        let expected = TestCamera.project(bulb.point, pose: sightings.pose, intrinsics: intrinsics)
        let isFound = sightings.spots.contains { spot in
            spot.bulb == bulb.id && expected.map { simd_distance(spot.pixel, $0) < 1.5 } == true
        }
        #expect(isFound)
    }
    #expect(sightings.spots.count == bulbs.count)
}

@Test
func triangulationAndConeWrap() throws {
    let treeHeight: Float = 2
    let base = SIMD3<Float>(0.4, -1.3, -3)
    let intrinsics = TestCamera.intrinsics(focal: 250, width: 320, height: 320)
    var dice = Dice(state: 11)
    let truth = TreeMap.standard.bulbs.map { base + $0 * treeHeight }
    let eyes = [-0.8, 0, 0.8].map { angle in
        base + SIMD3(3 * cos(Float(angle)), 1.1, 3 * sin(Float(angle)))
    }
    func isFacing(_ bulb: SIMD3<Float>, eye: SIMD3<Float>) -> Bool {
        let outward = SIMD3(bulb.x - base.x, 0, bulb.z - base.z)
        return simd_dot(outward, eye - bulb) > 0
    }
    var views = eyes.map { eye -> Sighting in
        let pose = TestCamera.looking(from: eye, at: base + SIMD3(0, 1, 0))
        var spots: [Sighting.Spot] = []
        for (bulb, point) in truth.enumerated() where isFacing(point, eye: eye) {
            let projected = TestCamera.project(point, pose: pose, intrinsics: intrinsics)
            guard let pixel = projected else { continue }
            let noise = SIMD2(
                Float.random(in: -0.5...0.5, using: &dice),
                Float.random(in: -0.5...0.5, using: &dice)
            )
            spots.append(Sighting.Spot(bulb: bulb, pixel: pixel + noise, size: 4))
        }
        let shift = SIMD3(
            Float.random(in: -0.003...0.003, using: &dice),
            Float.random(in: -0.003...0.003, using: &dice),
            Float.random(in: -0.003...0.003, using: &dice)
        )
        let noisy = TestCamera.nudged(
            pose, turn: Float.random(in: -0.001...0.001, using: &dice), shift: shift
        )
        return Sighting(intrinsics: intrinsics, pose: noisy, spots: spots)
    }
    let wrong = Sighting.Spot(bulb: 5, pixel: SIMD2(300, 20), size: 4)
    views[0] = Sighting(
        intrinsics: views[0].intrinsics,
        pose: views[0].pose,
        spots: views[0].spots.filter { $0.bulb != 5 } + [wrong]
    )
    let world = try #require(Triangulation.points(from: views))
    #expect(world.count == BlinkCode.bulbCount)
    let seenTwice = truth.indices.filter { bulb in
        eyes.filter { isFacing(truth[bulb], eye: $0) }.count >= 2
    }
    let errors = seenTwice.map { simd_distance(SIMD3<Float>(world[$0]), truth[$0]) }.sorted()
    #expect(seenTwice.count > 100)
    #expect(errors[errors.count / 2] / treeHeight < 0.01)
    let hidden = truth.indices.filter { bulb in
        !eyes.contains { isFacing(truth[bulb], eye: $0) }
    }
    let hiddenErrors = hidden.map { simd_distance(SIMD3<Float>(world[$0]), truth[$0]) }.sorted()
    #expect(hiddenErrors[hiddenErrors.count / 2] / treeHeight < 0.05)
    let map = try #require(TreeMap(world: world))
    let heights = map.bulbs.map(\.y)
    #expect(abs((heights.min() ?? 1) - 0) < 1e-5 && abs((heights.max() ?? 0) - 1) < 1e-5)
    #expect(map.bulbs[0].y < 0.15 && map.bulbs[299].y > 0.85)
}

private func synthFrame(
    at time: Double, step: Int, bulbs: [(id: Int, point: SIMD3<Float>)],
    width: Int, height: Int, intrinsics: simd_float3x3, dice: inout Dice
) -> Footage.Frame {
    let sway = Float(time)
    let shift = SIMD3<Float>(0.01 * sin(sway), 0.005 * cos(sway), 0)
    let pose = TestCamera.nudged(
        matrix_identity_float4x4, turn: 0.008 * sin(sway * 1.3), shift: shift
    )
    var luma = (0..<width * height).map { _ in UInt8.random(in: 12...28, using: &dice) }
    for y in 40..<43 {
        for x in 70..<73 { luma[y * width + x] = 250 }
    }
    for bulb in bulbs where BlinkCode.isLit(bulb.id, at: step) {
        let projected = TestCamera.project(bulb.point, pose: pose, intrinsics: intrinsics)
        guard let pixel = projected else { continue }
        let x = Int((pixel.x - 0.5).rounded(.down))
        let y = Int((pixel.y - 0.5).rounded(.down))
        for row in y...y + 1 where (0..<height).contains(row) {
            for col in x...x + 1 where (0..<width).contains(col) {
                luma[row * width + col] = UInt8.random(in: 170...200, using: &dice)
            }
        }
    }
    return Footage.Frame(luma: luma, time: time, pose: pose)
}

private struct Dice: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ z >> 30) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ z >> 27) &* 0x94d0_49bb_1331_11eb
        return z ^ z >> 31
    }
}

private enum TestCamera {
    static func intrinsics(focal: Float, width: Int, height: Int) -> simd_float3x3 {
        simd_float3x3(
            SIMD3(focal, 0, 0),
            SIMD3(0, focal, 0),
            SIMD3(Float(width) / 2, Float(height) / 2, 1)
        )
    }

    static func project(
        _ point: SIMD3<Float>, pose: simd_float4x4, intrinsics k: simd_float3x3
    ) -> SIMD2<Float>? {
        let local = pose.inverse * SIMD4(point, 1)
        guard local.z < 0 else { return nil }
        let u = k.columns.0.x * local.x / -local.z + k.columns.2.x
        let v = k.columns.1.y * local.y / local.z + k.columns.2.y
        return SIMD2(u, v)
    }

    static func looking(from eye: SIMD3<Float>, at target: SIMD3<Float>) -> simd_float4x4 {
        let forward = simd_normalize(target - eye)
        let right = simd_normalize(simd_cross(forward, SIMD3(0, 1, 0)))
        let up = simd_cross(right, forward)
        return simd_float4x4(SIMD4(right, 0), SIMD4(up, 0), SIMD4(-forward, 0), SIMD4(eye, 1))
    }

    static func nudged(_ pose: simd_float4x4, turn: Float, shift: SIMD3<Float>) -> simd_float4x4 {
        let axis = simd_normalize(SIMD3<Float>(1, 2, 0.5))
        let rotation = simd_float4x4(simd_quatf(angle: turn, axis: axis))
        var result = pose * rotation
        result.columns.3 += SIMD4(shift, 0)
        return result
    }
}
