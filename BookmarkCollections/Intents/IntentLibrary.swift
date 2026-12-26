import Foundation
import SwiftData

enum IntentSort: String, CaseIterable, Sendable {
    case dateAdded, dateModified, lastOpened, title
}

/// The library logic behind every App Intent, entity query, and the Spotlight
/// indexer. Intents stay thin wrappers over this type so it can be unit tested.
///
/// Every list excludes Recently Deleted and returns one row per `id`: the
/// oldest active row, so pre-F1 clone pairs show up once.
@MainActor
struct IntentLibrary {
    static let limitRange = 1...50

    let context: ModelContext
    let now: Date
    let calendar: Calendar
    let isUnlocked: Bool
    let paywallEnabled: Bool

    /// `isUnlocked` and `paywallEnabled` default to what the app and the
    /// Share Extension read, so intent saves honor the same free limit.
    init(
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current,
        isUnlocked: Bool = PurchaseAccess.isUnlocked,
        paywallEnabled: Bool = PaywallConfiguration.isEnforced
    ) {
        self.context = context
        self.now = now
        self.calendar = calendar
        self.isUnlocked = isUnlocked
        self.paywallEnabled = paywallEnabled
    }

    // MARK: - Lookups

    /// The oldest active row with `id`, or nil when only deleted rows remain.
    func activeBookmark(id: UUID) -> Bookmark? {
        var descriptor = FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.id == id && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\Bookmark.createdAt)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// One row per id, in input order. Missing or deleted ids are skipped.
    func activeBookmarks(ids: [UUID]) -> [Bookmark] {
        let byID = Dictionary(activeRows().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<UUID>()
        return ids.compactMap { id in
            guard seen.insert(id).inserted else { return nil }
            return byID[id]
        }
    }

    func collection(id: UUID) -> BookmarkCollection? {
        var descriptor = FetchDescriptor<BookmarkCollection>(
            predicate: #Predicate { $0.id == id },
            sortBy: [SortDescriptor(\BookmarkCollection.createdAt)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func collections() -> [BookmarkCollection] {
        let descriptor = FetchDescriptor<BookmarkCollection>(
            sortBy: [SortDescriptor(\BookmarkCollection.sortPosition), SortDescriptor(\BookmarkCollection.createdAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func activeCount(in collection: BookmarkCollection) -> Int {
        Self.activeCount(of: collection)
    }

    /// Active items in `collection`, one per id.
    nonisolated static func activeCount(of collection: BookmarkCollection) -> Int {
        Set((collection.bookmarks ?? []).lazy.filter { $0.deletedAt == nil }.map(\.id)).count
    }

    // MARK: - Lists

    /// Library search semantics (title, domain, URL, snippet body, collection
    /// name), newest first.
    func search(_ text: String) -> [Bookmark] {
        let query = LibraryDestination.searchQuery(text)
        return activeRows()
            .filter { LibraryDestination.allItems.matches($0, query: query) }
            .sorted(by: Self.newestFirst)
    }

    func find(
        query: String,
        kind: Bookmark.Kind?,
        collectionID: UUID?,
        favoritesOnly: Bool,
        sort: IntentSort,
        limit: Int
    ) -> [Bookmark] {
        let trimmed = LibraryDestination.searchQuery(query)
        let matches = activeRows().filter { bookmark in
            LibraryDestination.allItems.matches(bookmark, query: trimmed)
                && (kind == nil || bookmark.kind == kind)
                && (collectionID == nil || bookmark.collection?.id == collectionID)
                && (!favoritesOnly || bookmark.isFavorite)
        }
        return Array(matches.sorted(by: Self.comparator(for: sort)).prefix(Self.clamp(limit)))
    }

    func recent(kind: Bookmark.Kind?, limit: Int) -> [Bookmark] {
        let rows = activeRows().filter { kind == nil || $0.kind == kind }
        return Array(rows.sorted(by: Self.newestFirst).prefix(Self.clamp(limit)))
    }

    func favorites(limit: Int) -> [Bookmark] {
        let rows = activeRows().filter(\.isFavorite)
        return Array(rows.sorted(by: Self.newestFirst).prefix(Self.clamp(limit)))
    }

    // MARK: - Helpers

    static func clamp(_ limit: Int) -> Int {
        min(max(limit, limitRange.lowerBound), limitRange.upperBound)
    }

    /// Every active row, one per id (the oldest by `createdAt`).
    func activeRows() -> [Bookmark] {
        let descriptor = FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\Bookmark.createdAt)]
        )
        let rows = (try? context.fetch(descriptor)) ?? []
        var seen = Set<UUID>()
        return rows.filter { seen.insert($0.id).inserted }
    }

    private static func tieBreak(_ left: Bookmark, _ right: Bookmark) -> Bool {
        if left.createdAt != right.createdAt { return left.createdAt > right.createdAt }
        return left.id.uuidString < right.id.uuidString
    }

    static func newestFirst(_ left: Bookmark, _ right: Bookmark) -> Bool {
        tieBreak(left, right)
    }

    private static func comparator(for sort: IntentSort) -> (Bookmark, Bookmark) -> Bool {
        switch sort {
        case .dateAdded:
            return newestFirst
        case .dateModified:
            return { left, right in
                left.modifiedAt != right.modifiedAt ? left.modifiedAt > right.modifiedAt : tieBreak(left, right)
            }
        case .lastOpened:
            return { left, right in
                switch (left.lastOpenedAt, right.lastOpenedAt) {
                case let (l?, r?) where l != r: return l > r
                case (.some, nil): return true
                case (nil, .some): return false
                default: return tieBreak(left, right)
                }
            }
        case .title:
            return { left, right in
                let order = left.title.localizedStandardCompare(right.title)
                return order != .orderedSame ? order == .orderedAscending : tieBreak(left, right)
            }
        }
    }
}

// MARK: - Untuck

extension IntentLibrary {
    /// Active items never opened and older than 30 days (`UntuckRules`),
    /// oldest first.
    func forgotten(limit: Int) -> [Bookmark] {
        let rows = activeRows().filter { UntuckRules.isForgotten($0, now: now) }
        return Array(rows.sorted { !Self.newestFirst($0, $1) }.prefix(Self.clamp(limit)))
    }

    /// One random active item in scope, or nil when nothing matches.
    func surprise(
        collectionID: UUID?,
        kind: Bookmark.Kind?,
        using generator: inout some RandomNumberGenerator
    ) -> Bookmark? {
        let candidates = activeRows()
            .filter { bookmark in
                (collectionID == nil || bookmark.collection?.id == collectionID)
                    && (kind == nil || bookmark.kind == kind)
            }
            .sorted(by: Self.newestFirst)
        return candidates.randomElement(using: &generator)
    }

    /// Items saved on today's month and day in an earlier year, newest year
    /// first. On Feb 28 of a non-leap year, Feb 29 items count too.
    func onThisDay(limit: Int) -> [Bookmark] {
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        guard let year = today.year, let month = today.month, let day = today.day else { return [] }
        let includesLeapDay = month == 2 && day == 28 && !isLeapYear(year)
        let rows = activeRows().filter { bookmark in
            let saved = calendar.dateComponents([.year, .month, .day], from: bookmark.createdAt)
            guard let savedYear = saved.year, savedYear < year, saved.month == month else { return false }
            return saved.day == day || (includesLeapDay && saved.day == 29)
        }
        return Array(rows.sorted(by: Self.newestFirst).prefix(Self.clamp(limit)))
    }

    private func isLeapYear(_ year: Int) -> Bool {
        guard let feb = calendar.date(from: DateComponents(year: year, month: 2)) else { return false }
        return calendar.range(of: .day, in: .month, for: feb)?.count == 29
    }
}
