import Foundation

enum BookmarkSort: String, CaseIterable, Identifiable {
    case dateAdded
    case dateModified
    case title
    case domain
    case lastOpened

    var id: String { rawValue }

    func descriptors(ascending: Bool) -> [SortDescriptor<Bookmark>] {
        let order: SortOrder = ascending ? .forward : .reverse
        let primary: SortDescriptor<Bookmark>

        switch self {
        case .dateAdded:
            primary = SortDescriptor(\Bookmark.createdAt, order: order)
        case .dateModified:
            primary = SortDescriptor(\Bookmark.modifiedAt, order: order)
        case .title:
            primary = SortDescriptor(\Bookmark.title, order: order)
        case .domain:
            primary = SortDescriptor(\Bookmark.domain, order: order)
        case .lastOpened:
            primary = SortDescriptor(\Bookmark.lastOpenedAt, order: order)
        }

        // Equal-id clones exist, so createdAt keeps their order stable.
        return [primary, SortDescriptor(\Bookmark.id), SortDescriptor(\Bookmark.createdAt)]
    }
}

extension Bookmark {
    /// Oldest first, ties broken by id. The library query is unsorted because
    /// sorting in the store is slow with image data.
    static func isOlder(_ left: Bookmark, _ right: Bookmark) -> Bool {
        if left.createdAt != right.createdAt {
            return left.createdAt < right.createdAt
        }
        return left.id.uuidString < right.id.uuidString
    }
}

