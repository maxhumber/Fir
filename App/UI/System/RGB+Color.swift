import SwiftUI

nonisolated extension RGB {
    init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        self.r = UInt8((min(1, max(0, resolved.red)) * 255).rounded())
        self.g = UInt8((min(1, max(0, resolved.green)) * 255).rounded())
        self.b = UInt8((min(1, max(0, resolved.blue)) * 255).rounded())
    }

    var color: Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }
}
