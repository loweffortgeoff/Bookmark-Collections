import Foundation
import SwiftData

enum SaveResult {
    case created(Bookmark)
    case updated(Bookmark)
    case restored(Bookmark)
}

extension BookmarkRepository {
    enum LimitError: Swift.Error, LocalizedError, Equatable {
        case limitReached

        var errorDescription: String? {
            "You can save up to 10 bookmarks free. Unlock Tucked for Life to save more."
        }
    }

    enum SnippetError: Swift.Error, LocalizedError, Equatable {
        case emptyBody
        case notASnippet

        var errorDescription: String? {
            switch self {
            case .emptyBody: "A snippet needs some text."
            case .notASnippet: "That bookmark is not a snippet."
            }
        }
    }
}

/// A saved bookmark whose normalized URL matches an address being captured.
/// Lives here so the Share Extension compiles it too.
struct ExistingLinkMatch: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case active(savedAt: Date, collectionName: String?)
        case recentlyDeleted
    }

    let bookmarkPersistentID: PersistentIdentifier
    let status: Status

    func noticeText(relativeTo now: Date = Date()) -> String {
        switch status {
        case let .active(savedAt, collectionName):
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .full
            let relative = formatter.localizedString(for: savedAt, relativeTo: now)
            if let collectionName {
                return String(localized: "Already tucked · saved \(relative) in \(collectionName)")
            }
            return String(localized: "Already tucked · saved \(relative)")
        case .recentlyDeleted:
            return String(localized: "In Recently Deleted · saving will restore it.")
        }
    }

    init(bookmarkPersistentID: PersistentIdentifier, status: Status) {
        self.bookmarkPersistentID = bookmarkPersistentID
        self.status = status
    }

    @MainActor
    init(bookmark: Bookmark) {
        bookmarkPersistentID = bookmark.persistentModelID
        status = bookmark.deletedAt == nil
            ? .active(savedAt: bookmark.createdAt, collectionName: bookmark.collection?.name)
            : .recentlyDeleted
    }
}

@MainActor
struct BookmarkRepository {
    let context: ModelContext
    let isUnlocked: Bool
    let paywallEnabled: Bool

    init(
        context: ModelContext,
        isUnlocked: Bool = PurchaseAccess.isUnlocked,
        paywallEnabled: Bool = PaywallConfiguration.isEnforced
    ) {
        self.context = context
        self.isUnlocked = isUnlocked
        self.paywallEnabled = paywallEnabled
    }

    func save(
        url value: String,
        collection: BookmarkCollection? = nil,
        favorite: Bool = false,
        preserveOrganization: Bool = false
    ) throws -> SaveResult {
        try saveLink(
            url: value, collection: collection, favorite: favorite,
            keepCollection: preserveOrganization, keepFavorite: preserveOrganization
        )
    }

    /// `nil` keeps that field on an update or a restore. On a create, `nil`
    /// means no collection and not a favorite. A set value changes only its
    /// own field.
    func saveKeepingUnsetFields(
        url value: String,
        collection: BookmarkCollection?,
        favorite: Bool?
    ) throws -> SaveResult {
        try saveLink(
            url: value, collection: collection, favorite: favorite ?? false,
            keepCollection: collection == nil, keepFavorite: favorite == nil
        )
    }

    /// Share capture, text import and URL drop may preserve organization; the Add Link form keeps explicit values.
    func saveSharedLink(
        url: String,
        collection: BookmarkCollection?,
        favorite: Bool,
        preserveOrganization: Bool,
        suggestedTitle: String?,
        faviconData: Data?,
        previewImageData: Data?,
        metadataWasFetched: Bool
    ) throws -> SaveResult {
        try saveLink(
            url: url, collection: collection, favorite: favorite,
            keepCollection: preserveOrganization, keepFavorite: preserveOrganization
        ) { bookmark in
            if bookmark.title.isEmpty, let suggestedTitle, !suggestedTitle.isEmpty {
                bookmark.title = suggestedTitle
            }
            if bookmark.faviconData == nil { bookmark.faviconData = faviconData }
            if bookmark.previewImageData == nil { bookmark.previewImageData = previewImageData }
            if metadataWasFetched {
                bookmark.metadataState = .ready
                bookmark.lastMetadataRefreshAt = Date()
            }
        }
    }

    func sharedLinkMatch(url: String) throws -> Bookmark? {
        let normalizedString = try NormalizedURL(url).string
        let matches = try context.fetch(FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.normalizedURLString == normalizedString },
            sortBy: [SortDescriptor(\Bookmark.createdAt), SortDescriptor(\Bookmark.id)]
        ))
        return matches.first(where: { $0.deletedAt == nil }) ?? matches.first
    }

    /// The active (or else Recently Deleted) bookmark for `rawURL`, or nil when
    /// the address is invalid or unsaved. Never creates or changes anything.
    func existingLinkMatch(for rawURL: String, applyUserEnteredFixup: Bool = false) throws -> ExistingLinkMatch? {
        let value = applyUserEnteredFixup ? NormalizedURL.userEntered(rawURL) : rawURL
        guard (try? NormalizedURL(value)) != nil else { return nil }
        return try sharedLinkMatch(url: value).map(ExistingLinkMatch.init(bookmark:))
    }

    private func saveLink(
        url value: String,
        collection: BookmarkCollection?,
        favorite: Bool,
        keepCollection: Bool,
        keepFavorite: Bool,
        prepare: (Bookmark) -> Void = { _ in }
    ) throws -> SaveResult {
        let normalized = try NormalizedURL(value)
        let normalizedString = normalized.string
        let descriptor = FetchDescriptor<Bookmark>(
            predicate: #Predicate { bookmark in
                bookmark.normalizedURLString == normalizedString
            },
            sortBy: [SortDescriptor(\Bookmark.createdAt), SortDescriptor(\Bookmark.id)]
        )
        let matches = try context.fetch(descriptor)
        let now = Date()

        let result: SaveResult
        if let existing = matches.first(where: { $0.deletedAt == nil }) {
            if !keepCollection { existing.collection = collection }
            if !keepFavorite { existing.isFavorite = favorite }
            existing.modifiedAt = now
            result = .updated(existing)
        } else if let deleted = matches.first {
            try assertCanCreate()
            deleted.deletedAt = nil
            if !keepCollection { deleted.collection = collection }
            if !keepFavorite { deleted.isFavorite = favorite }
            deleted.modifiedAt = now
            result = .restored(deleted)
        } else {
            try assertCanCreate()
            let bookmark = Bookmark(
                urlString: value,
                normalizedURLString: normalizedString,
                createdAt: now
            )
            bookmark.domain = normalized.url.host?.lowercased() ?? ""
            bookmark.collection = collection
            bookmark.isFavorite = favorite
            bookmark.metadataState = .pending
            context.insert(bookmark)
            result = .created(bookmark)
        }

        switch result {
        case let .created(bookmark), let .updated(bookmark), let .restored(bookmark):
            prepare(bookmark)
        }
        try context.save()
        return result
    }

    @discardableResult
    func saveImage(
        data: Data,
        title: String,
        collection: BookmarkCollection? = nil,
        favorite: Bool = false
    ) throws -> Bookmark {
        try assertCanCreate()
        let now = Date()
        let bookmark = Bookmark(urlString: "", normalizedURLString: "", createdAt: now)
        bookmark.kind = .image
        bookmark.title = Self.deriveImageTitle(title, savedAt: now)
        bookmark.previewImageData = data
        bookmark.collection = collection
        bookmark.isFavorite = favorite
        bookmark.metadataState = .ready
        context.insert(bookmark)
        try context.save()
        return bookmark
    }

    /// Keep a real name for an image, but fall back to "Image — <date> at <time>" when the
    /// name is empty or is a system-generated file name. Some apps share images
    /// with names like "Text E7E68F18-C014-4DD4-84DC-5366C8A8F1B2", which mean
    /// nothing to the user.
    static func deriveImageTitle(_ title: String?, savedAt date: Date) -> String {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !needsImageFallbackTitle(trimmed) { return trimmed }
        // The time tells apart images saved on the same day (Geoff, 2026-12-11).
        return "Image — \(date.formatted(date: .abbreviated, time: .shortened))"
    }

    static func needsImageFallbackTitle(_ title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.range(of: uuidPattern, options: .regularExpression) != nil
    }

    /// Retitle image bookmarks saved before deriveImageTitle existed, or synced
    /// from a build that predates it. Only empty or UUID-style titles change, so
    /// running it on every activation is safe. The date is the save date, and
    /// modifiedAt is left alone so the library order does not shift.
    @discardableResult
    func repairSystemImageTitles() throws -> Int {
        // Narrow in the store first: a full fetch loads every stored image.
        // Include empty titles and prefixes covering Foundation whitespace and
        // newlines. The exact trim and UUID checks below reject false positives.
        let imageKind = Bookmark.Kind.image.rawValue
        let unicodeWhitespace = #Predicate<Bookmark> {
            ($0.title >= "\u{0085}" && $0.title < "\u{00A1}")
                || ($0.title >= "\u{2000}" && $0.title < "\u{2060}")
                || $0.title.starts(with: "\u{1680}") || $0.title.starts(with: "\u{3000}")
        }
        let candidates = FetchDescriptor<Bookmark>(predicate: #Predicate {
            $0.kindRawValue == imageKind
                && ($0.title < "!" || $0.title.contains("-") || unicodeWhitespace.evaluate($0))
        })
        let images = try context.fetch(candidates)
            .filter { Self.needsImageFallbackTitle($0.title) }
        for image in images {
            image.title = Self.deriveImageTitle(image.title, savedAt: image.createdAt)
        }
        if !images.isEmpty { try context.save() }
        return images.count
    }

    /// The first four UUID groups are enough, so a cut-off name still matches.
    private static let uuidPattern =
        "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}"

    /// Fall back to the snippet's first meaningful line when no title was given.
    nonisolated static func deriveSnippetTitle(_ title: String, body: String) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty { return trimmedTitle }

        let firstLine = body
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? ""
        if firstLine.isEmpty { return "Snippet" }
        return firstLine.count > 80 ? "\(firstLine.prefix(80))…" : firstLine
    }

    @discardableResult
    func saveSnippet(
        title: String = "",
        body: String,
        sourceURL: String? = nil,
        collection: BookmarkCollection? = nil,
        favorite: Bool = false
    ) throws -> Bookmark {
        try assertCanCreate()
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else { throw SnippetError.emptyBody }

        let now = Date()
        // A snippet keeps an empty normalized URL so link de-duplication,
        // which always queries with a parsed NormalizedURL, can never match it.
        let bookmark = Bookmark(urlString: "", normalizedURLString: "", createdAt: now)
        bookmark.kind = .text
        bookmark.snippetBody = trimmedBody
        bookmark.title = Self.deriveSnippetTitle(title, body: trimmedBody)
        Self.applySource(sourceURL, to: bookmark)
        bookmark.collection = collection
        bookmark.isFavorite = favorite
        bookmark.metadataState = .ready
        context.insert(bookmark)
        try context.save()
        return bookmark
    }

    func updateSnippet(
        _ bookmark: Bookmark,
        title: String,
        body: String,
        sourceURL: String?,
        collection: BookmarkCollection?,
        isFavorite: Bool
    ) throws {
        guard bookmark.kind == .text else { throw SnippetError.notASnippet }
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else { throw SnippetError.emptyBody }

        bookmark.snippetBody = trimmedBody
        bookmark.title = Self.deriveSnippetTitle(title, body: trimmedBody)
        Self.applySource(sourceURL, to: bookmark)
        bookmark.collection = collection
        bookmark.isFavorite = isFavorite
        bookmark.modifiedAt = Date()
        try context.save()
    }

    /// A snippet's source link is optional, so an unparseable one is dropped
    /// rather than costing the user the text they were trying to keep.
    static func applySource(_ sourceURL: String?, to bookmark: Bookmark) {
        let trimmed = sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty, let normalized = try? NormalizedURL(trimmed) else {
            bookmark.urlString = ""
            bookmark.domain = ""
            return
        }
        bookmark.urlString = trimmed
        bookmark.domain = normalized.url.host?.lowercased() ?? ""
    }

    func reconcileDuplicates() throws {
        // The empty check is not redundant with the kind filter. A build that
        // predates a kind maps that unknown raw value to `.link`, so a synced
        // snippet arrives here looking like a link. Every such record shares an
        // empty normalized URL, so grouping would treat them all as duplicates
        // of one another and hard-delete every one but the oldest. Only records
        // with a real normalized URL can ever be link duplicates.
        let bookmarks = try context.fetch(FetchDescriptor<Bookmark>())
            .filter { $0.kind == .link && !$0.normalizedURLString.isEmpty }
        let groups = Dictionary(grouping: bookmarks, by: \Bookmark.normalizedURLString)
        var changed = false

        for group in groups.values where group.count > 1 {
            let orderedByCreation = group.sorted { left, right in
                if left.createdAt == right.createdAt {
                    return left.id.uuidString < right.id.uuidString
                }
                return left.createdAt < right.createdAt
            }
            // Canonical is the earliest record. deletedAt is mutable and syncs
            // late, so it must never choose the canonical: two devices could
            // pick different ones and delete both.
            guard let canonical = orderedByCreation.first else { continue }
            let mostRecentlyModified = group.max { left, right in
                if left.modifiedAt == right.modifiedAt {
                    return left.id.uuidString < right.id.uuidString
                }
                return left.modifiedAt < right.modifiedAt
            } ?? canonical
            // Same id and createdAt means a copy of the same record (one
            // backup imported on two devices). createdAt is not changed by
            // sync (JSON import can write it, with the same value for the same
            // id). Deleting either copy would be a guess, and each device would
            // delete the other's, so canonical and its clones all survive.
            let survivors = orderedByCreation.filter {
                $0 === canonical || ($0.id == canonical.id && $0.createdAt == canonical.createdAt)
            }
            let distinctMembers = orderedByCreation.filter { member in
                !survivors.contains { $0 === member }
            }
            // A group of only clones has nothing to merge. Writing to it would
            // revive a copy the user deleted.
            guard !distinctMembers.isEmpty else { continue }

            let isFavorite = group.contains(where: \Bookmark.isFavorite)
            let lastOpenedAt = group.compactMap(\.lastOpenedAt).max()
            let survivorIsActive = survivors.contains { $0.deletedAt == nil }
            let distinctIsActive = distinctMembers.contains { $0.deletedAt == nil }
            // Read before any delete below, since the winner may be deleted.
            let mergedTitle = mostRecentlyModified.title
            let mergedCollection = mostRecentlyModified.collection
            let mergedModifiedAt = mostRecentlyModified.modifiedAt

            for member in distinctMembers {
                context.delete(member)
            }
            for survivor in survivors {
                survivor.isFavorite = isFavorite
                survivor.title = mergedTitle
                survivor.collection = mergedCollection
                survivor.modifiedAt = mergedModifiedAt
                survivor.lastOpenedAt = lastOpenedAt
                // An active survivor decides: leave deletedAt alone, so a copy
                // the user deleted stays deleted. Revive only when a deleted
                // set would otherwise lose a copy that was still active.
                if !survivorIsActive && distinctIsActive { survivor.deletedAt = nil }
            }
            changed = true
        }

        if changed {
            try context.save()
        }
    }

    func markOpened(_ bookmark: Bookmark, at date: Date = Date()) throws {
        bookmark.lastOpenedAt = date
        try context.save()
    }

    func setFavorite(_ bookmark: Bookmark, to isFavorite: Bool) throws {
        bookmark.isFavorite = isFavorite
        bookmark.modifiedAt = Date()
        try context.save()
    }

    func move(_ bookmark: Bookmark, to collection: BookmarkCollection?) throws {
        bookmark.collection = collection
        bookmark.modifiedAt = Date()
        try context.save()
    }

    func softDelete(_ bookmark: Bookmark, at date: Date = Date()) throws {
        bookmark.deletedAt = date
        bookmark.modifiedAt = date
        try context.save()
    }

    func restore(_ bookmark: Bookmark) throws {
        try assertCanCreate()
        bookmark.deletedAt = nil
        bookmark.modifiedAt = Date()
        try context.save()
    }

    func permanentlyDelete(_ bookmark: Bookmark) throws {
        context.delete(bookmark)
        try context.save()
    }

    @discardableResult
    func purgeExpiredDeleted(now: Date = Date()) throws -> Int {
        let expirationDate = now.addingTimeInterval(-30 * 24 * 60 * 60)
        // Fetch only deleted rows: a full fetch loads every stored image.
        let deleted = try context.fetch(
            FetchDescriptor<Bookmark>(predicate: #Predicate { $0.deletedAt != nil })
        )
        let expired = try deleted.filter { bookmark in
            guard let deletedAt = bookmark.deletedAt, deletedAt < expirationDate else { return false }
            // Another device may revive this link and remove its active duplicate.
            return try bookmark.kind != .link || !hasActiveLink(normalizedURL: bookmark.normalizedURLString)
        }
        for bookmark in expired {
            context.delete(bookmark)
        }
        if !expired.isEmpty {
            try context.save()
        }
        return expired.count
    }

    /// Unknown kinds count as links, as `Bookmark.kind` maps them.
    private func hasActiveLink(normalizedURL: String) throws -> Bool {
        let imageKind = Bookmark.Kind.image.rawValue
        let textKind = Bookmark.Kind.text.rawValue
        return try context.fetchCount(FetchDescriptor<Bookmark>(predicate: #Predicate {
            $0.normalizedURLString == normalizedURL && $0.deletedAt == nil
                && $0.kindRawValue != imageKind && $0.kindRawValue != textKind
        })) > 0
    }

    private func assertCanCreate() throws {
        guard paywallEnabled, !isUnlocked else { return }
        // Count in the store. Fetching rows would load every stored image.
        let activeBookmarkCount = try context.fetchCount(
            FetchDescriptor<Bookmark>(predicate: #Predicate { $0.deletedAt == nil })
        )
        guard BookmarkLimit.canCreate(activeBookmarkCount: activeBookmarkCount, isUnlocked: isUnlocked) else {
            throw LimitError.limitReached
        }
    }
}
