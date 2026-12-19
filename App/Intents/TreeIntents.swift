import AppIntents
import Foundation

// MARK: - Power

enum TreePower: String, AppEnum {
    case on
    case off

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Power")
    static let caseDisplayRepresentations: [TreePower: DisplayRepresentation] = [
        .on: "On", .off: "Off",
    ]
}

/// Siri: "Turn Fir on" / "Turn off the tree in Fir". Connects over BLE in the background and toggles power.
struct SetTreePowerIntent: AppIntent {
    @Parameter(title: "Power", default: .on) var power: TreePower
    @Dependency private var tree: Tree

    static let title: LocalizedStringResource = "Set Tree Power"
    static let description = IntentDescription(
        "Turn the tree lights on or off.",
        categoryName: "Tree",
        searchKeywords: ["power", "on", "off", "lights", "tree"]
    )
    static let supportedModes: IntentModes = .background

    static var parameterSummary: some ParameterSummary {
        Summary("Turn tree \(\.$power)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await tree.apply { tree.setPower(power == .on) }
        return .result(dialog: tree.isOn ? "Turned the tree on." : "Turned the tree off.")
    }
}

// MARK: - Playback

/// Siri: "Play Candlelit Pine in Fir". Uploads and starts any built-in, edited, or custom preset.
struct PlaySceneIntent: AppIntent {
    @Parameter(title: "Scene") var scene: SceneEntity
    @Dependency private var tree: Tree

    static let title: LocalizedStringResource = "Play Scene"
    static let description = IntentDescription(
        "Play a lighting scene on the tree.",
        categoryName: "Tree",
        searchKeywords: ["play", "scene", "preset", "lights", "tree"]
    )
    static let supportedModes: IntentModes = .background

    static var parameterSummary: some ParameterSummary {
        Summary("Play \(\.$scene)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<SceneEntity> {
        let preset = tree.library.preset(id: scene.id)
        guard let preset else { throw AppIntentError.Unrecoverable.entityNotFound }
        try await tree.apply { tree.play(preset) }
        return .result(value: scene, dialog: "Playing \(preset.name).")
    }
}

/// Siri: "Shuffle Fir". Picks a different preset at random and returns the chosen `SceneEntity` to Shortcuts.
struct ShuffleTreeIntent: AppIntent {
    @Dependency private var tree: Tree

    static let title: LocalizedStringResource = "Shuffle Tree"
    static let description = IntentDescription(
        "Play a random lighting scene on the tree.",
        categoryName: "Tree",
        searchKeywords: ["shuffle", "random", "lights", "tree"]
    )
    static let supportedModes: IntentModes = .background

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<SceneEntity?> {
        try await tree.apply { tree.shuffle() }
        let entity = tree.playing.map { SceneEntity($0, in: tree.library) }
        return .result(value: entity, dialog: "Playing \(tree.title).")
    }
}

// MARK: - Brightness

/// Siri: "Dim Fir" / Shortcuts: set 0–100% (0% powers the controller off without losing the saved level).
struct SetBrightnessIntent: AppIntent {
    @Parameter(title: "Brightness", default: 80, controlStyle: .field, inclusiveRange: (0, 100))
    var brightness: Int
    @Dependency private var tree: Tree

    static let title: LocalizedStringResource = "Set Tree Brightness"
    static let description = IntentDescription(
        "Set the tree brightness from 0 to 100 percent. Setting 0 turns the tree off.",
        categoryName: "Tree",
        searchKeywords: ["brightness", "dim", "bright", "lights", "tree"]
    )
    static let supportedModes: IntentModes = .background

    static var parameterSummary: some ParameterSummary {
        Summary("Set tree brightness to \(\.$brightness)%")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await tree.apply { tree.setBrightness(brightness) }
        let dialog: IntentDialog =
            tree.isOn ? "Set brightness to \(tree.brightness)%." : "Turned the tree off."
        return .result(dialog: dialog)
    }
}

// MARK: - Shortcuts

/// Registers ready-to-use Siri phrases and Shortcuts tiles without manual user setup.
struct FirShortcuts: AppShortcutsProvider {
    static let shortcutTileColor = ShortcutTileColor.grayGreen

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SetTreePowerIntent(),
            phrases: [
                "Turn \(.applicationName) \(\.$power)",
                "Turn \(\.$power) \(.applicationName)",
                "Turn \(\.$power) the tree in \(.applicationName)",
            ],
            shortTitle: "Tree Power",
            systemImageName: "power"
        )
        AppShortcut(
            intent: PlaySceneIntent(),
            phrases: [
                "Play \(\.$scene) in \(.applicationName)",
                "Set \(.applicationName) to \(\.$scene)",
                "Play \(\.$scene) on \(.applicationName)",
            ],
            shortTitle: "Play Scene",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: SetBrightnessIntent(),
            phrases: ["Set \(.applicationName) brightness", "Dim \(.applicationName)"],
            shortTitle: "Set Brightness",
            systemImageName: "sun.max"
        )
        AppShortcut(
            intent: ShuffleTreeIntent(),
            phrases: ["Shuffle \(.applicationName)", "Shuffle the tree in \(.applicationName)"],
            shortTitle: "Shuffle Tree",
            systemImageName: "shuffle"
        )
    }
}
