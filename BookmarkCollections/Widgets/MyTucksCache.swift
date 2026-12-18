import Foundation

enum TuckSource: String, Sendable, CaseIterable {
    case recent, favorites, collection, forgotten
}

struct MyTucksCache: Codable, Sendable {
    static let kind = "MyTucks"
    static var location: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.loweffortapps.BookmarkCollections")?
            .appendingPathComponent("MyTucks.plist")
    }

    struct Folder: Codable {
        let name: String
        var ids: [UUID] = []
    }

    struct Row: Codable, Identifiable {
        let id: UUID
        let kind: String
        var title: String?
        var thumbnail: Data?
    }

    var version = 1
    var recent: [UUID] = []
    var favorites: [UUID] = []
    var forgotten: [UUID] = []
    var collections: [UUID: Folder] = [:]
    var items: [UUID: Row] = [:]

    // nil means a missing configuration, distinct from an empty source.
    func rows(_ source: TuckSource, _ folder: UUID?, limit: Int, previews: Bool) -> [Row]? {
        let ids: [UUID]
        switch source {
        case .recent: ids = recent
        case .favorites: ids = favorites
        case .forgotten: ids = forgotten
        case .collection:
            guard let folder, let record = collections[folder] else { return nil }
            ids = record.ids
        }
        return ids.prefix(limit).compactMap { id in
            guard let row = items[id] else { return nil }
            return previews ? row : Row(id: id, kind: row.kind)
        }
    }

    static func read(from url: URL? = location) -> Self? {
        guard let url, let data = try? Data(contentsOf: url),
              let cache = try? PropertyListDecoder().decode(Self.self, from: data),
              cache.version == 1 else { return nil }
        return cache
    }

    // Embed the bounded derivatives so replacement and cleanup are one operation.
    func publish(to url: URL) throws {
        let data = try PropertyListEncoder().encode(self)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
}
