nonisolated struct PreviewLayer: Equatable, Sendable {
    var motion: Motion
    var colors: [RGB]
    var speed = 50
    var direction = 5
    var isReversed = false
    var density = 1.0

    var isOverlay: Bool {
        motion.isSparse || (density < 0.95) || colors.contains(.off)
    }

    nonisolated enum Motion: String, Sendable {
        case still
        case breathe
        case twinkle
        case sparkle
        case flow
        case chase
        case swirl
        case wave
        case flame
        case waterfall
        case meteor
        case fireworks

        var isSparse: Bool {
            switch self {
            case .sparkle, .fireworks, .meteor, .waterfall: true
            default: false
            }
        }
    }
}
