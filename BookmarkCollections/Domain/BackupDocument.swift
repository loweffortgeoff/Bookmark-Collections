import Foundation

struct BackupDocument: Codable, Sendable {
    /// Version 2 adds `images` (v1.3.0). Older Tucked builds refuse a v2 file.
    static let currentVersion = 2

    let version: Int
    let exportedAt: Date
    let collections: [CollectionRecord]
    let bookmarks: [BookmarkRecord]
    let snippets: [SnippetRecord]
    let images: [ImageRecord]

    init(
        version: Int = currentVersion,
        exportedAt: Date,
        collections: [CollectionRecord],
        bookmarks: [BookmarkRecord],
        snippets: [SnippetRecord] = [],
        images: [ImageRecord] = []
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.collections = collections
        self.bookmarks = bookmarks
        self.snippets = snippets
        self.images = images
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        collections = try container.decode([CollectionRecord].self, forKey: .collections)
        bookmarks = try container.decode([BookmarkRecord].self, forKey: .bookmarks)
        snippets = try container.decodeIfPresent([SnippetRecord].self, forKey: .snippets) ?? []
        images = try container.decodeIfPresent([ImageRecord].self, forKey: .images) ?? []
    }

    struct CollectionRecord: Codable, Sendable {
        let id: UUID
        let name: String
        let sortPosition: Int
        let createdAt: Date
        let modifiedAt: Date
        let symbolName: String?

        init(
            id: UUID,
            name: String,
            sortPosition: Int,
            createdAt: Date,
            modifiedAt: Date,
            symbolName: String? = nil
        ) {
            self.id = id
            self.name = name
            self.sortPosition = sortPosition
            self.createdAt = createdAt
            self.modifiedAt = modifiedAt
            self.symbolName = symbolName
        }
    }

    struct BookmarkRecord: Codable, Sendable {
        let id: UUID
        let urlString: String
        let normalizedURLString: String
        let title: String
        let domain: String
        let isFavorite: Bool
        let collectionID: UUID?
        let createdAt: Date
        let modifiedAt: Date
        let deletedAt: Date?
        let lastOpenedAt: Date?
    }

    struct SnippetRecord: Codable, Sendable {
        let id: UUID
        let title: String
        let body: String
        let sourceUrl: String?
        let isFavorite: Bool
        let collectionID: UUID?
        let createdAt: Date
        let modifiedAt: Date
        let deletedAt: Date?
        let lastOpenedAt: Date?
    }

    /// An image bookmark. `imageData` holds the stored bytes as base64
    /// (`Data`'s default `Codable`), so a restore needs no downsampling.
    struct ImageRecord: Codable, Sendable {
        let id: UUID
        let title: String
        let imageData: Data
        let recognizedText: String?
        let isFavorite: Bool
        let collectionID: UUID?
        let createdAt: Date
        let modifiedAt: Date
        let deletedAt: Date?
        let lastOpenedAt: Date?
    }

    enum Error: Swift.Error, Equatable, LocalizedError {
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case .unsupportedVersion:
                String(localized: "This backup was made by a newer version of Tucked. Update Tucked, then import it again.")
            }
        }
    }
}

struct ImportSummary: Equatable, Sendable {
    var newCount = 0
    var duplicateCount = 0
    var restoredCount = 0
    var failedLines: [String] = []
    /// A text or image import met the free limit part way. The items before
    /// it are saved; the rest were not tried.
    var stoppedAtLimit = false
    /// Images a drop held, saved or not. Any image makes the drop summary
    /// read "Items Dropped" (spec §5.3).
    var imageCount = 0
}

