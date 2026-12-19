import Foundation

nonisolated enum Preset: Codable, Identifiable, Hashable, Sendable {
    case scene(LightScene)
    case picture(Picture)

    var id: String {
        switch self {
        case .scene(let scene): scene.id
        case .picture(let picture): picture.id
        }
    }

    var name: String {
        switch self {
        case .scene(let scene): scene.name
        case .picture(let picture): picture.name
        }
    }

    var scene: LightScene? {
        guard case .scene(let scene) = self else { return nil }
        return scene
    }

    var isEditable: Bool {
        switch self {
        case .scene(let scene): scene.isEditable
        case .picture: true
        }
    }

    nonisolated enum Origin: String, CaseIterable, Sendable {
        case original = "Original"
        case custom = "Custom"
        case edited = "Edited"
    }
}
