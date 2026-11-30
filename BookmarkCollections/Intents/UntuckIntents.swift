import AppIntents
import Foundation
import SwiftUI

// Rediscovery intents run in the background (no execution mode declared).

struct ShowForgottenIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Forgotten"
    static let description = IntentDescription(
        "Returns bookmarks you saved more than 30 days ago and never opened, oldest first.",
        categoryName: "Rediscover",
        searchKeywords: ["untuck", "old", "unread", "forgotten"]
    )

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) forgotten bookmarks from Tucked")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let limit = limit
        let (entities, thumbnails) = try await MainActor.run {
            let rows = try IntentLibrary.shared().forgotten(limit: limit)
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        let dialog = entities.isEmpty
            ? "Nothing forgotten right now."
            : IntentDialogText.found(entities.count)
        return .result(
            value: entities, dialog: "\(dialog)",
            view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
        )
    }
}

struct SurpriseMeIntent: AppIntent {
    static let title: LocalizedStringResource = "Surprise Me"
    static let description = IntentDescription(
        "Picks one random bookmark from Tucked, optionally from a collection or of one kind.",
        categoryName: "Rediscover",
        searchKeywords: ["random", "untuck", "shuffle", "surprise"]
    )

    @Parameter(title: "Collection", description: "Only pick from this collection.")
    var collection: CollectionAppEntity?

    @Parameter(title: "Kind", description: "Only pick a link, an image, or a snippet.")
    var kind: BookmarkKindAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Pick a random bookmark from Tucked") {
            \.$collection
            \.$kind
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity?> & ProvidesDialog & ShowsSnippetView {
        let collectionID = collection?.id
        let kind = kind?.kind
        let picked = try await MainActor.run { () -> (BookmarkAppEntity, Data?)? in
            let library = try IntentLibrary.shared()
            if let collectionID, library.collection(id: collectionID) == nil {
                throw IntentFailure.collectionMissing
            }
            var generator = SystemRandomNumberGenerator()
            guard let row = library.surprise(collectionID: collectionID, kind: kind, using: &generator) else {
                return nil
            }
            return (BookmarkAppEntity(row), SnippetThumbnails.make(for: [row])[row.id])
        }
        guard let picked else {
            return .result(value: nil, dialog: "Nothing to surprise you with yet.", view: EmptyView())
        }
        let (entity, thumbnail) = picked
        return .result(
            value: entity, dialog: "Here's one from Tucked.",
            view: BookmarkCardSnippet(bookmark: entity, thumbnail: thumbnail)
        )
    }
}

struct OnThisDayIntent: AppIntent {
    static let title: LocalizedStringResource = "On This Day"
    static let description = IntentDescription(
        "Returns bookmarks you saved on today's date in earlier years, newest first.",
        categoryName: "Rediscover",
        searchKeywords: ["anniversary", "memories", "untuck", "today"]
    )

    @Parameter(
        title: "Limit",
        description: "The most bookmarks to return, from 1 to 50.",
        default: 5,
        inclusiveRange: (1, 50)
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$limit) bookmarks saved on this day from Tucked")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let limit = limit
        let (entities, thumbnails) = try await MainActor.run {
            let rows = try IntentLibrary.shared().onThisDay(limit: limit)
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        let dialog = entities.isEmpty
            ? "Nothing tucked on this day in earlier years."
            : IntentDialogText.found(entities.count)
        return .result(
            value: entities, dialog: "\(dialog)",
            view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails)
        )
    }
}
