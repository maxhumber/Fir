import Foundation
import simd

nonisolated enum LEDCalibration {
    private static let gamma = 2.2
    private static let greenLeak = 0.23
    // H80C5 green diodes overpower red in yellow/orange mixes (Govee Home sends ffff00 as ff7f00).
    private static let yellowGreenScale = 0.5

    static func picture(_ color: RGB) -> RGB {
        let level = linear(color)
        let warmth = level.x * (1 - level.z)
        let green = level.y * (1 - (1 - yellowGreenScale) * warmth)
        let red = level.x + greenLeak * green
        return pack(simd_clamp(SIMD3(red, green, level.z), .zero, SIMD3(repeating: 1)))
    }

    static func scene(_ color: RGB) -> RGB {
        let r = Double(color.r) / 255
        let g = Double(color.g) / 255
        let b = Double(color.b) / 255
        let warmth = r * (1 - b)
        let scaledG = (g * (1 - (1 - yellowGreenScale) * warmth) * 255).rounded()
        return RGB(color.r, UInt8(max(0, min(255, Int(scaledG)))), color.b)
    }

    private static func linear(_ color: RGB) -> SIMD3<Double> {
        let channels = color.bytes.map { pow(Double($0) / 255, gamma) }
        return SIMD3(channels[0], channels[1], channels[2])
    }

    private static func pack(_ level: SIMD3<Double>) -> RGB {
        let bytes = (level * 255).rounded(.toNearestOrAwayFromZero)
        return RGB(UInt8(bytes.x), UInt8(bytes.y), UInt8(bytes.z))
    }
}
