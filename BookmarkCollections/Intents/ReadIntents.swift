import AppIntents
import Foundation
import SwiftUI

// Read intents run in the background (no execution mode declared) and never
// bring Tucked forward. Read intents are free for everyone.

enum IntentDialogText {
    /// "Found 1 bookmark." / "Found 3 bookmarks."
    static func found(_ count: Int) -> String {
        count == 1 ? "Found 1 bookmark." : "Found \(count) bookmarks."
    }
}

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

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let query = query ?? ""
        let kind = kind?.kind
        let collectionID = collection?.id
        let favoritesOnly = favoritesOnly
        let sort = sort.sort
        let limit = limit
        let (entities, thumbnails) = try await MainActor.run {
            let library = try IntentLibrary.shared()
            if let collectionID, library.collection(id: collectionID) == nil {
                throw IntentFailure.collectionMissing
            }
            let rows = library.find(
                query: query, kind: kind, collectionID: collectionID,
                favoritesOnly: favoritesOnly, sort: sort, limit: limit
            )
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        let dialog = entities.isEmpty ? "No bookmarks match." : IntentDialogText.found(entities.count)
        return .result(
            value: entities, dialog: "\(dialog)",
            view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
        )
    }
}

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

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let kind = kind?.kind
        let limit = limit
        let (entities, thumbnails) = try await MainActor.run {
            let rows = try IntentLibrary.shared().recent(kind: kind, limit: limit)
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        let dialog = entities.isEmpty ? "Nothing tucked yet." : IntentDialogText.found(entities.count)
        return .result(
            value: entities, dialog: "\(dialog)",
            view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
        )
    }
}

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

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let limit = limit
        let (entities, thumbnails) = try await MainActor.run {
            let rows = try IntentLibrary.shared().favorites(limit: limit)
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        let dialog = entities.isEmpty ? "No favorites yet." : IntentDialogText.found(entities.count)
        return .result(
            value: entities, dialog: "\(dialog)",
            view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
        )
    }
}
