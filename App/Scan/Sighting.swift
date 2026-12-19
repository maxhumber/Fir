import simd

nonisolated struct Ray: Sendable {
    let origin: SIMD3<Double>
    let direction: SIMD3<Double>
}

nonisolated struct Sighting: Sendable {
    let intrinsics: simd_float3x3
    let pose: simd_float4x4
    let spots: [Spot]

    var bulbs: Set<Int> {
        Set(spots.map(\.bulb))
    }

    func ray(through pixel: SIMD2<Float>) -> Ray {
        let fx = intrinsics.columns.0.x
        let fy = intrinsics.columns.1.y
        let offset = pixel - SIMD2(intrinsics.columns.2.x, intrinsics.columns.2.y)
        let world = pose * SIMD4<Float>(offset.x / fx, -offset.y / fy, -1, 0)
        let direction = simd_normalize(SIMD3(world.x, world.y, world.z))
        let origin = SIMD3(pose.columns.3.x, pose.columns.3.y, pose.columns.3.z)
        return Ray(origin: SIMD3<Double>(origin), direction: SIMD3<Double>(direction))
    }

    struct Spot: Equatable, Sendable {
        let bulb: Int
        let pixel: SIMD2<Float>
        let size: Int
    }
}
