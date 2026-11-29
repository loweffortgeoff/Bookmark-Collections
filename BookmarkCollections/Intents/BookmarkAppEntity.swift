import AppIntents
import CoreTransferable
import Foundation

/// A Tucked bookmark (link, image, or snippet). `id` is `Bookmark.id`, a
/// public contract.
struct BookmarkAppEntity: AppEntity, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Bookmark",
        numericFormat: "\(placeholder: .int) bookmarks"
    )
    static let defaultQuery = BookmarkEntityQuery()

    let id: UUID

    @Property(title: "Title")
    var title: String

    @Property(title: "URL")
    var url: URL?

    @Property(title: "Domain")
    var domain: String

    @Property(title: "Kind")
    var kind: BookmarkKindAppEnum

    @Property(title: "Collection")
    var collection: CollectionAppEntity?

    @Property(title: "Is Favorite")
    var isFavorite: Bool

    @Property(title: "Date Added")
    var createdAt: Date

    @Property(title: "Date Modified")
    var modifiedAt: Date

    @Property(title: "Last Opened")
    var lastOpenedAt: Date?

    @Property(title: "Snippet Text")
    var snippetBody: String?

    /// Domain, else collection name. Shown under the title.
    var subtitle: String? {
        if !domain.isEmpty { return domain }
        return collection?.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: subtitle.map { "\($0)" },
            image: .init(systemName: kind.systemImage)
        )
    }

    @MainActor
    init(_ bookmark: Bookmark) {
        self.init(bookmark, collection: bookmark.collection.map(CollectionAppEntity.init))
    }

    /// Takes a prebuilt collection entity, so a batch (the Spotlight index)
    /// counts each collection's items once.
    @MainActor
    init(_ bookmark: Bookmark, collection: CollectionAppEntity?) {
        id = bookmark.id
        title = Self.displayTitle(for: bookmark)
        url = Self.url(for: bookmark)
        domain = bookmark.domain
        kind = BookmarkKindAppEnum(bookmark.kind)
        self.collection = collection
        isFavorite = bookmark.isFavorite
        createdAt = bookmark.createdAt
        modifiedAt = bookmark.modifiedAt
        lastOpenedAt = bookmark.lastOpenedAt
        snippetBody = bookmark.kind == .text ? bookmark.snippetBody : nil
    }

    static let missingTitle = "Deleted bookmark"

    /// Stands in for a bookmark a saved shortcut still names after it was
    /// deleted or purged, so the intent runs and says "That bookmark is no
    /// longer in Tucked." instead of Shortcuts asking for another one.
    init(missingID id: UUID) {
        self.id = id
        title = Self.missingTitle
        url = nil
        domain = ""
        kind = .link
        collection = nil
        isFavorite = false
        createdAt = .distantPast
        modifiedAt = .distantPast
        lastOpenedAt = nil
        snippetBody = nil
    }

    /// Title, else domain, else the snippet's first line.
    @MainActor
    static func displayTitle(for bookmark: Bookmark) -> String {
        let title = bookmark.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { return title }
        if !bookmark.domain.isEmpty { return bookmark.domain }
        if bookmark.kind == .text {
            return BookmarkRepository.deriveSnippetTitle("", body: bookmark.snippetBody)
        }
        return bookmark.urlString.isEmpty ? "Untitled" : bookmark.urlString
    }

    /// Links, and snippets with a source link. Images have none.
    @MainActor
    private static func url(for bookmark: Bookmark) -> URL? {
        guard bookmark.kind != .image, !bookmark.urlString.isEmpty else { return nil }
        return URL(string: bookmark.urlString)
    }
}

extension BookmarkAppEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { (entity: BookmarkAppEntity) -> String in
            entity.snippetBody ?? entity.url?.absoluteString ?? entity.title
        }
    }
}

struct BookmarkEntityQuery: EntityStringQuery {
    /// Active bookmarks resolve normally. An id with no active row resolves to
    /// a placeholder; every intent that takes a bookmark checks again and
    /// throws `bookmarkMissing`.
    func entities(for identifiers: [UUID]) async throws -> [BookmarkAppEntity] {
        try await MainActor.run {
            let active = Dictionary(
                try IntentLibrary.shared().activeBookmarks(ids: identifiers).map { ($0.id, BookmarkAppEntity($0)) },
                uniquingKeysWith: { first, _ in first }
            )
            var seen = Set<UUID>()
            return identifiers.compactMap { id in
                guard seen.insert(id).inserted else { return nil }
                return active[id] ?? BookmarkAppEntity(missingID: id)
            }
        }
    }

    func entities(matching string: String) async throws -> [BookmarkAppEntity] {
        try await MainActor.run {
            try IntentLibrary.shared().search(string).map(BookmarkAppEntity.init)
        }
    }

    func suggestedEntities() async throws -> [BookmarkAppEntity] {
        try await MainActor.run {
            try IntentLibrary.shared().recent(kind: nil, limit: 20).map(BookmarkAppEntity.init)
        }
    }
}

/// Lets a Spotlight item carry this entity (`associateAppEntity`). Tucked
/// builds its own Spotlight items, so the default attribute set is unused.
extension BookmarkAppEntity: IndexedEntity {}

extension BookmarkAppEntity: URLRepresentableEntity {
    static var urlRepresentation: URLRepresentation {
        "\(\.$url)"
    }
}
