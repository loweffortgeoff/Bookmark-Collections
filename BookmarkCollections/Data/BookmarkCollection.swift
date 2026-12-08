import Foundation
import SwiftData

@Model
final class BookmarkCollection {
    static let defaultSymbolName = "folder"

    var id: UUID = UUID()
    var name: String = ""
    var symbolName: String? = nil
    var sortPosition: Int = 0
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \Bookmark.collection)
    var bookmarks: [Bookmark]?

    var resolvedSymbolName: String {
        Self.normalizedSymbolName(symbolName) ?? Self.defaultSymbolName
    }

    init(
        id: UUID = UUID(),
        name: String,
        sortPosition: Int,
        createdAt: Date = Date(),
        modifiedAt: Date? = nil,
        symbolName: String? = nil
    ) {
        self.id = id
        self.name = name
        self.symbolName = Self.normalizedSymbolName(symbolName)
        self.sortPosition = sortPosition
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt ?? createdAt
        self.bookmarks = []
    }

    static func normalizedSymbolName(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed != defaultSymbolName
        else {
            return nil
        }
        return trimmed
    }
}

