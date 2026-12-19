import AppIntents
import CoreSpotlight
import Foundation

// MARK: - Entity

/// Playable preset exposed to Siri, Shortcuts, and Spotlight search ("Play Aurora Stars in Fir").
struct SceneEntity: IndexedEntity {
    let id: String
    @Property(title: "Name") var name: String
    let subtitle: String?

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Scene", numericFormat: "\(placeholder: .int) scenes"
    )
    static let defaultQuery = SceneQuery()

    init(_ preset: Preset, in library: Library) {
        self.id = preset.id
        self.subtitle = library.origin(of: preset)?.rawValue ?? preset.scene?.category
        self.name = preset.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: subtitle.map { "\($0)" },
            image: .init(systemName: "sparkles")
        )
    }

    static func all(in library: Library) -> [SceneEntity] {
        let favoriteIDs = Set(library.favoriteIDs)
        let rest = library.presets
            .filter { !favoriteIDs.contains($0.id) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return (library.favorites + rest).map { SceneEntity($0, in: library) }
    }

    static func suggested(in library: Library) -> [SceneEntity] {
        let picks = library.favorites.isEmpty ? library.presets : library.favorites
        return picks.map { SceneEntity($0, in: library) }
    }

    /// Pushes all presets (favourites first) into CoreSpotlight so presets launch from Spotlight.
    static func index(in library: Library) async {
        let entities = all(in: library)
        try? await CSSearchableIndex.default().indexAppEntities(entities)
    }
}

// MARK: - Query

/// Resolves preset entities by ID, Siri voice match, or Shortcuts picker list.
struct SceneQuery: EntityStringQuery, EnumerableEntityQuery, IndexedEntityQuery {
    @Dependency private var tree: Tree

    @MainActor
    func entities(for identifiers: [String]) async throws -> [SceneEntity] {
        let wanted = Set(identifiers)
        let library = tree.library
        return library.presets.filter { wanted.contains($0.id) }.map {
            SceneEntity($0, in: library)
        }
    }

    @MainActor
    func entities(matching string: String) async throws -> [SceneEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = SceneEntity.all(in: tree.library)
        return query.isEmpty ? all : all.filter { $0.name.localizedStandardContains(query) }
    }

    @MainActor
    func allEntities() async throws -> [SceneEntity] {
        SceneEntity.all(in: tree.library)
    }

    @MainActor
    func suggestedEntities() async throws -> [SceneEntity] {
        SceneEntity.suggested(in: tree.library)
    }

    func reindexEntities(
        for identifiers: [String], indexDescription: CSSearchableIndexDescription
    ) async throws {
        let items = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(items)
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        let items = try await allEntities()
        try await CSSearchableIndex.default().indexAppEntities(items)
    }
}
