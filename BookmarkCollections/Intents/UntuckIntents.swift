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
        let entities = try await MainActor.run {
            try IntentLibrary.shared().forgotten(limit: limit).map(BookmarkAppEntity.init)
        }
        let dialog = entities.isEmpty
            ? "Nothing forgotten. You've opened everything older than 30 days."
            : IntentDialogText.found(entities.count)
        return .result(value: entities, dialog: "\(dialog)", view: BookmarkListSnippet(bookmarks: entities))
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
        let entity = try await MainActor.run {
            let library = try IntentLibrary.shared()
            if let collectionID, library.collection(id: collectionID) == nil {
                throw IntentFailure.collectionMissing
            }
            var generator = SystemRandomNumberGenerator()
            return library.surprise(collectionID: collectionID, kind: kind, using: &generator)
                .map(BookmarkAppEntity.init)
        }
        guard let entity else {
            return .result(value: nil, dialog: "Nothing to surprise you with yet.", view: EmptyView())
        }
        return .result(value: entity, dialog: "Here's one from Tucked.", view: BookmarkCardSnippet(bookmark: entity))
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
        let entities = try await MainActor.run {
            try IntentLibrary.shared().onThisDay(limit: limit).map(BookmarkAppEntity.init)
        }
        let dialog = entities.isEmpty
            ? "Nothing tucked on this day in earlier years."
            : IntentDialogText.found(entities.count)
        return .result(value: entities, dialog: "\(dialog)", view: BookmarkListSnippet(bookmarks: entities))
    }
}
