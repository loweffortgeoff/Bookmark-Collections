import AppIntents
import Foundation
import SwiftUI

// Rediscovery intents run in the background (no execution mode declared).
// Each comes in two types, as the read intents do: the plain name is the
// iOS 26 / macOS 26 intent with a live, tappable card, and the
// `…LegacyIntent` twin draws the static card on earlier systems. See the
// note at the top of ReadIntents.swift.

// MARK: - Show Forgotten

@available(iOS 26.0, macOS 26.0, *)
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

    #if os(macOS)
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.forgotten(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.tappableStaticCard)
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let outcome = try await BookmarkLists.forgotten(limit: limit, thumbnails: false)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", snippetIntent: outcome.liveCard)
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "ShowForgottenIntent")
@available(macOS, deprecated: 26.0, renamed: "ShowForgottenIntent")
struct ShowForgottenLegacyIntent: AppIntent {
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
        let outcome = try await BookmarkLists.forgotten(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.staticCard)
    }
}

// MARK: - Surprise Me

/// The random pick behind both Surprise Me twins.
enum SurprisePick {
    static let emptyDialog = "Nothing to surprise you with yet."
    static let foundDialog = "Here's one from Tucked."

    static func pick(
        collection: CollectionAppEntity?, kind: BookmarkKindAppEnum?, thumbnail: Bool
    ) async throws -> (entity: BookmarkAppEntity, thumbnail: Data?)? {
        let collectionID = collection?.id
        let kind = kind?.kind
        return try await MainActor.run { () -> (entity: BookmarkAppEntity, thumbnail: Data?)? in
            let library = try IntentLibrary.shared()
            if let collectionID, library.collection(id: collectionID) == nil {
                throw IntentFailure.collectionMissing
            }
            var generator = SystemRandomNumberGenerator()
            guard let row = library.surprise(collectionID: collectionID, kind: kind, using: &generator) else {
                return nil
            }
            let preview = thumbnail ? SnippetThumbnails.make(for: [row])[row.id] : nil
            return (BookmarkAppEntity(row), preview)
        }
    }
}

@available(iOS 26.0, macOS 26.0, *)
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

    #if os(macOS)
    /// macOS 27.3 draws no live card, so the Mac gets the static card with a
    /// tappable row. See the note at the top of ReadIntents.swift.
    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity?> & ProvidesDialog & ShowsSnippetView {
        guard let picked = try await SurprisePick.pick(collection: collection, kind: kind, thumbnail: true) else {
            return .result(value: nil, dialog: "\(SurprisePick.emptyDialog)", view: AnyView(EmptyView()))
        }
        return .result(
            value: picked.entity, dialog: "\(SurprisePick.foundDialog)",
            view: AnyView(BookmarkCardSnippet(bookmark: picked.entity, thumbnail: picked.thumbnail, opensOnTap: true))
        )
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity?> & ProvidesDialog & ShowsSnippetIntent {
        guard let picked = try await SurprisePick.pick(collection: collection, kind: kind, thumbnail: false) else {
            return .result(value: nil, dialog: "\(SurprisePick.emptyDialog)", snippetIntent: EmptySnippetIntent())
        }
        return .result(
            value: picked.entity, dialog: "\(SurprisePick.foundDialog)",
            snippetIntent: BookmarkCardSnippetIntent(id: picked.entity.id)
        )
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "SurpriseMeIntent")
@available(macOS, deprecated: 26.0, renamed: "SurpriseMeIntent")
struct SurpriseMeLegacyIntent: AppIntent {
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
        guard let picked = try await SurprisePick.pick(collection: collection, kind: kind, thumbnail: true) else {
            return .result(value: nil, dialog: "\(SurprisePick.emptyDialog)", view: EmptyView())
        }
        return .result(
            value: picked.entity, dialog: "\(SurprisePick.foundDialog)",
            view: BookmarkCardSnippet(bookmark: picked.entity, thumbnail: picked.thumbnail)
        )
    }
}

// MARK: - On This Day

@available(iOS 26.0, macOS 26.0, *)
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

    #if os(macOS)
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetView {
        let outcome = try await BookmarkLists.onThisDay(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.tappableStaticCard)
    }
    #else
    func perform() async throws -> some IntentResult & ReturnsValue<[BookmarkAppEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let outcome = try await BookmarkLists.onThisDay(limit: limit, thumbnails: false)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", snippetIntent: outcome.liveCard)
    }
    #endif
}

@available(iOS, deprecated: 26.0, renamed: "OnThisDayIntent")
@available(macOS, deprecated: 26.0, renamed: "OnThisDayIntent")
struct OnThisDayLegacyIntent: AppIntent {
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
        let outcome = try await BookmarkLists.onThisDay(limit: limit, thumbnails: true)
        return .result(value: outcome.entities, dialog: "\(outcome.dialog)", view: outcome.staticCard)
    }
}
