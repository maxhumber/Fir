import Foundation
import simd

nonisolated struct Library: Codable, Equatable, Sendable {
    var custom: [Preset] = []
    var edits: [String: String] = [:]
    var names: [String: String] = [:]
    var deleted: Set<String> = []
    var map: TreeMap?
    private var savedFavoriteIDs: [String]?

    private static let builtInScenes = LightScene.originals + LightScene.all
    private static let builtInByID = Dictionary(
        uniqueKeysWithValues: builtInScenes.map { ($0.id, $0) }
    )
    private static let originalIDs = Set(LightScene.originals.map(\.id))

    var presets: [Preset] {
        let builtIn = Self.builtInScenes.filter { !deleted.contains($0.id) }
        return custom + builtIn.map { .scene(edited($0)) }
    }

    var scenes: [LightScene] {
        presets.compactMap(\.scene)
    }

    var stockScenes: [LightScene] {
        LightScene.all.filter { !deleted.contains($0.id) }.map(edited)
    }

    var stockCategories: [String] {
        var seen = Set<String>()
        return stockScenes.map(\.category).filter { seen.insert($0).inserted }
    }

    var favoriteIDs: [String] {
        savedFavoriteIDs ?? LightScene.startingFavorites.filter { !deleted.contains($0) }
    }

    var favorites: [Preset] {
        favoriteIDs.compactMap(preset(id:))
    }

    var bulbs: [SIMD3<Float>] {
        let mapped = map?.bulbs ?? []
        return (mapped.count == TreeMap.bulbCount) ? mapped : TreeMap.standard.bulbs
    }

    // MARK: - Queries

    func preset(id: String) -> Preset? {
        if let match = custom.first(where: { $0.id == id }) { return match }
        guard !deleted.contains(id), let scene = Self.builtInByID[id] else { return nil }
        return .scene(edited(scene))
    }

    func origin(of preset: Preset) -> Preset.Origin? {
        switch preset {
        case .picture:
            .custom
        case .scene(let scene) where (edits[scene.id] != nil) || (names[scene.id] != nil):
            .edited
        case .scene(let scene) where custom.contains { $0.id == scene.id }:
            .custom
        case .scene(let scene) where Self.originalIDs.contains(scene.id):
            .original
        case .scene:
            nil
        }
    }

    func isFavorite(_ preset: Preset) -> Bool {
        favoriteIDs.contains(preset.id)
    }

    func builtIn(_ scene: LightScene) -> LightScene? {
        Self.builtInByID[scene.id]
    }

    func duplicate(_ preset: Preset) -> Preset {
        switch preset {
        case .picture(var picture):
            picture.id = UUID().uuidString
            picture.name = "\(picture.name) Copy"
            return .picture(picture)
        case .scene(var scene):
            let isCustom = custom.contains { $0.id == scene.id }
            scene.customID = UUID().uuidString
            scene.name = isCustom ? "\(scene.name) Copy" : "My \(scene.name)"
            return .scene(scene)
        }
    }

    // MARK: - Mutations

    mutating func toggleFavorite(_ preset: Preset) {
        var ids = favoriteIDs
        if let index = ids.firstIndex(of: preset.id) {
            ids.remove(at: index)
        } else {
            ids.append(preset.id)
        }
        savedFavoriteIDs = ids
    }

    mutating func save(_ preset: Preset) {
        if case .scene(let scene) = preset, let builtIn = builtIn(scene) {
            edits[scene.id] = (builtIn.param == scene.param) ? nil : scene.param
            names[scene.id] = (builtIn.name == scene.name) ? nil : scene.name
        } else if let index = custom.firstIndex(where: { $0.id == preset.id }) {
            custom[index] = preset
        } else {
            savedFavoriteIDs = favoriteIDs + [preset.id]
            custom.insert(preset, at: 0)
        }
    }

    mutating func delete(_ preset: Preset) {
        savedFavoriteIDs = favoriteIDs.filter { $0 != preset.id }
        if custom.contains(where: { $0.id == preset.id }) {
            custom.removeAll { $0.id == preset.id }
        } else {
            deleted.insert(preset.id)
            edits[preset.id] = nil
            names[preset.id] = nil
        }
    }

    mutating func restoreDeleted() {
        deleted = []
    }

    mutating func reset() {
        deleted = []
        edits = [:]
        names = [:]
        savedFavoriteIDs = nil
    }

    private func edited(_ scene: LightScene) -> LightScene {
        var copy = scene
        copy.param = edits[scene.id] ?? scene.param
        copy.name = names[scene.id] ?? scene.name
        return copy
    }
}
