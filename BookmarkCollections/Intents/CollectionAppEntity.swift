import AppIntents
import Foundation

/// A Tucked collection. `id` is `BookmarkCollection.id`, a public contract.
struct CollectionAppEntity: AppEntity, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Collection",
        numericFormat: "\(placeholder: .int) collections"
    )
    static let defaultQuery = CollectionEntityQuery()

    let id: UUID

    @Property(title: "Name")
    var name: String

    @Property(title: "Item Count")
    var itemCount: Int

    @Property(title: "Date Created")
    var createdAt: Date

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: itemCount == 1 ? "1 item" : "\(itemCount) items",
            image: .init(systemName: "folder")
        )
    }

    static let missingName = "Deleted collection"

    /// Stands in for a collection a saved shortcut still names after it was
    /// deleted, so the intent says "That collection is no longer in Tucked."
    init(missingID id: UUID) {
        self.id = id
        name = Self.missingName
        itemCount = 0
        createdAt = .distantPast
    }

    @MainActor
    init(_ collection: BookmarkCollection) {
        id = collection.id
        name = collection.name
        itemCount = IntentLibrary.activeCount(of: collection)
        createdAt = collection.createdAt
    }
}

struct CollectionEntityQuery: EntityStringQuery {
    func entities(for identifiers: [UUID]) async throws -> [CollectionAppEntity] {
        try await MainActor.run {
            let library = try IntentLibrary.shared()
            return identifiers.map { id in
                library.collection(id: id).map(CollectionAppEntity.init) ?? CollectionAppEntity(missingID: id)
            }
        }
    }

    func entities(matching string: String) async throws -> [CollectionAppEntity] {
        try await MainActor.run {
            try IntentLibrary.shared().collections()
                .filter { $0.name.localizedCaseInsensitiveContains(string) }
                .map(CollectionAppEntity.init)
        }
    }

    func suggestedEntities() async throws -> [CollectionAppEntity] {
        try await MainActor.run {
            try IntentLibrary.shared().collections().map(CollectionAppEntity.init)
        }
    }
}
