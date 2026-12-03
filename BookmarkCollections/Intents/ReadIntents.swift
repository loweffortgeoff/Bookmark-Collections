import AppIntents
import Foundation
import SwiftUI

// Read intents run in the background (no execution mode declared) and never
// bring Tucked forward. Read intents are free for everyone.
//
// Each list intent comes in two types. One perform() cannot return both a
// static card (`result(view:)`) and a live card (`result(snippetIntent:)`):
// the result types differ. So the plain name (for example
// `RecentBookmarksIntent`) is the iOS 26 / macOS 26 intent, whose card rows
// open the bookmark when tapped. The `…LegacyIntent` twin draws the static
// card on earlier systems. It is deprecated at 26, which hides it from the
// Shortcuts action list there. Delete the legacy twins when the deployment
// target reaches 26. Both twins share one loader in `BookmarkLists`.
//
// On macOS the plain-name intents return the static card with tappable rows
// (`tappableStaticCard`) instead of the live card: macOS 27.3 draws no live
// card. See DECISIONS.md, 2026-12-03.

enum IntentDialogText {
    /// "Found 1 bookmark." / "Found 3 bookmarks."
    static func found(_ count: Int) -> String {
        count == 1 ? "Found 1 bookmark." : "Found \(count) bookmarks."
    }
}

/// What a list intent hands back: the bookmarks, the spoken line, and (for
/// the static card only) the row previews.
struct BookmarkListOutcome: Sendable {
    let entities: [BookmarkAppEntity]
    let dialog: String
    let thumbnails: [UUID: Data]

    var ids: [UUID] { entities.map(\.id) }
}

/// The fetch behind each list intent, shared by both twins. The live card
/// reads its own previews, so `thumbnails` is false for the iOS 26 twins.
enum BookmarkLists {
    @MainActor
    private static func outcome(_ rows: [Bookmark], empty: String, thumbnails: Bool) -> BookmarkListOutcome {
        BookmarkListOutcome(
            entities: rows.map(BookmarkAppEntity.init),
            dialog: rows.isEmpty ? empty : IntentDialogText.found(rows.count),
            thumbnails: thumbnails ? SnippetThumbnails.forList(rows) : [:]
        )
    }

    static func find(
        query: String?, kind: BookmarkKindAppEnum?, collection: CollectionAppEntity?,
        favoritesOnly: Bool, sort: BookmarkSortAppEnum, limit: Int, thumbnails: Bool
    ) async throws -> BookmarkListOutcome {
        let query = query ?? ""
        let kind = kind?.kind
        let collectionID = collection?.id
        let sort = sort.sort
        return try await MainActor.run {
            let library = try IntentLibrary.shared()
            if let collectionID, library.collection(id: collectionID) == nil {
                throw IntentFailure.collectionMissing
            }
            let rows = library.find(
                query: query, kind: kind, collectionID: collectionID,
                favoritesOnly: favoritesOnly, sort: sort, limit: limit
            )
            return outcome(rows, empty: "No bookmarks match.", thumbnails: thumbnails)
        }
    }

    static func recent(kind: BookmarkKindAppEnum?, limit: Int, thumbnails: Bool) async throws -> BookmarkListOutcome {
        let kind = kind?.kind
        return try await MainActor.run {
            let rows = try IntentLibrary.shared().recent(kind: kind, limit: limit)
            return outcome(rows, empty: "Nothing tucked yet.", thumbnails: thumbnails)
        }
    }

    static func favorites(limit: Int, thumbnails: Bool) async throws -> BookmarkListOutcome {
        try await MainActor.run {
            let rows = try IntentLibrary.shared().favorites(limit: limit)
            return outcome(rows, empty: "No favorites yet.", thumbnails: thumbnails)
        }
    }

    static func forgotten(limit: Int, thumbnails: Bool) async throws -> BookmarkListOutcome {
        try await MainActor.run {
            let rows = try IntentLibrary.shared().forgotten(limit: limit)
            return outcome(rows, empty: "Nothing forgotten right now.", thumbnails: thumbnails)
        }
    }

    static func onThisDay(limit: Int, thumbnails: Bool) async throws -> BookmarkListOutcome {
        try await MainActor.run {
            let rows = try IntentLibrary.shared().onThisDay(limit: limit)
            return outcome(rows, empty: "Nothing tucked on this day in earlier years.", thumbnails: thumbnails)
        }
    }
}

extension BookmarkListOutcome {
    /// The static card, for the legacy twins.
    var staticCard: BookmarkListSnippet {
        BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
    }

    /// The static card with tappable rows, for the macOS 26 intents. Shortcuts,
    /// Siri, and Spotlight on macOS 27.3 draw no live (`SnippetIntent`) card at
    /// all, even a plain Text one, but they draw this card and run its row
    /// buttons (checked 2026-12-03).
    @available(iOS 26.0, macOS 26.0, *)
    var tappableStaticCard: BookmarkListSnippet {
        BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails, opensOnTap: true)
    }

    /// The live card, for the iOS 26 twins.
    @available(iOS 26.0, macOS 26.0, *)
    var liveCard: BookmarkListSnippetIntent {
        BookmarkListSnippetIntent(ids: ids)
    }
}

// MARK: - Find Bookmarks

@available(iOS 26.0, macOS 26.0, *)
struct FindBookmarksIntent: AppIntent {
    static let title: LocalizedStringResource = "Find Bookmarks"
    static let description = IntentDescription(
        "Searches your Tucked library by text, kind, collection, and favorite, and returns the matching bookmarks.",
        categoryName: "Browse",
        searchKeywords: ["search", "bookmark", "link", "snippet"]
    )

    @Parameter(
        title: "Search Text",
        description: "Matches titles, domains, web addresses, snippet text, and collection names."
    )
    var query: String?

    @Parameter(title: "Kind", description: "Only return links, images, or snippets.")
    var kind: BookmarkKindAppEnum?

    @Parameter(title: "Collection", description: "Only return bookmarks in this collection.")
    var collection: CollectionAppEntity?

    @Parameter(title: "Favorites Only", description: "Only return favorite bookmarks.", default: false)
    var favoritesOnly: Bool

    @Parameter(title: "Sort By", description: "The order of the results.", default: .dateAdded)
    var sort: BookmarkSortAppEnum

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 10,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Find \(\.$query) in Tucked") {
            \.$kind
            \.$collection
            \.$favoritesOnly
            \.$sort
            \.$limit
        }
    }

    #if os(macOS)
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.find(
            query: query, kind: kind, collection: collection,
            favoritesOnly: favoritesOnly, sort: sort, limit: limit, thumbnails: true
        )
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.tappableStaticCard)
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let outcome = try await BookmarkLists.find(
            query: query, kind: kind, collection: collection,
            favoritesOnly: favoritesOnly, sort: sort, limit: limit, thumbnails: false
        )
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", snippetIntent: outcome.liveCard)
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "FindBookmarksIntent")
@available(macOS, deprecated: 26.0, renamed: "FindBookmarksIntent")
struct FindBookmarksLegacyIntent: AppIntent {
    static let title: LocalizedStringResource = "Find Bookmarks"
    static let description = IntentDescription(
        "Searches your Tucked library by text, kind, collection, and favorite, and returns the matching bookmarks.",
        categoryName: "Browse",
        searchKeywords: ["search", "bookmark", "link", "snippet"]
    )

    @Parameter(
        title: "Search Text",
        description: "Matches titles, domains, web addresses, snippet text, and collection names."
    )
    var query: String?

    @Parameter(title: "Kind", description: "Only return links, images, or snippets.")
    var kind: BookmarkKindAppEnum?

    @Parameter(title: "Collection", description: "Only return bookmarks in this collection.")
    var collection: CollectionAppEntity?

    @Parameter(title: "Favorites Only", description: "Only return favorite bookmarks.", default: false)
    var favoritesOnly: Bool

    @Parameter(title: "Sort By", description: "The order of the results.", default: .dateAdded)
    var sort: BookmarkSortAppEnum

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 10,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Find \(\.$query) in Tucked") {
            \.$kind
            \.$collection
            \.$favoritesOnly
            \.$sort
            \.$limit
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.find(
            query: query, kind: kind, collection: collection,
            favoritesOnly: favoritesOnly, sort: sort, limit: limit, thumbnails: true
        )
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.staticCard)
    }
}

// MARK: - Recent Bookmarks

@available(iOS 26.0, macOS 26.0, *)
struct RecentBookmarksIntent: AppIntent {
    static let title: LocalizedStringResource = "Recent Bookmarks"
    static let description = IntentDescription(
        "Returns the bookmarks you saved most recently in Tucked, newest first.",
        categoryName: "Browse",
        searchKeywords: ["latest", "new", "bookmark"]
    )

    @Parameter(title: "Kind", description: "Only return links, images, or snippets.")
    var kind: BookmarkKindAppEnum?

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) recent bookmarks from Tucked") {
            \.$kind
        }
    }

    #if os(macOS)
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.recent(kind: kind, limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.tappableStaticCard)
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let outcome = try await BookmarkLists.recent(kind: kind, limit: limit, thumbnails: false)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", snippetIntent: outcome.liveCard)
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "RecentBookmarksIntent")
@available(macOS, deprecated: 26.0, renamed: "RecentBookmarksIntent")
struct RecentBookmarksLegacyIntent: AppIntent {
    static let title: LocalizedStringResource = "Recent Bookmarks"
    static let description = IntentDescription(
        "Returns the bookmarks you saved most recently in Tucked, newest first.",
        categoryName: "Browse",
        searchKeywords: ["latest", "new", "bookmark"]
    )

    @Parameter(title: "Kind", description: "Only return links, images, or snippets.")
    var kind: BookmarkKindAppEnum?

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) recent bookmarks from Tucked") {
            \.$kind
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.recent(kind: kind, limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.staticCard)
    }
}

// MARK: - Show Favorites

@available(iOS 26.0, macOS 26.0, *)
struct ShowFavoritesIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Favorites"
    static let description = IntentDescription(
        "Returns your favorite bookmarks in Tucked, newest first.",
        categoryName: "Browse",
        searchKeywords: ["star", "starred", "favorite", "bookmark"]
    )

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) favorites from Tucked")
    }

    #if os(macOS)
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.favorites(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.tappableStaticCard)
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let outcome = try await BookmarkLists.favorites(limit: limit, thumbnails: false)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", snippetIntent: outcome.liveCard)
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "ShowFavoritesIntent")
@available(macOS, deprecated: 26.0, renamed: "ShowFavoritesIntent")
struct ShowFavoritesLegacyIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Favorites"
    static let description = IntentDescription(
        "Returns your favorite bookmarks in Tucked, newest first.",
        categoryName: "Browse",
        searchKeywords: ["star", "starred", "favorite", "bookmark"]
    )

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) favorites from Tucked")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.favorites(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.staticCard)
    }
}
