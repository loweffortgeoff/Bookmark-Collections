import AppIntents
import Foundation
import SwiftUI

// Save and organize intents run in the background (no execution mode
// declared). Saves follow the app's dedupe, restore, and free-limit rules.

struct SaveLinkIntent: AppIntent {
    static let title: LocalizedStringResource = "Save Link"
    static let description = IntentDescription(
        "Saves a web address to Tucked. Saving a link that is already tucked updates it, and saving one in Recently Deleted restores it.",
        categoryName: "Save",
        searchKeywords: ["add", "bookmark", "url", "tuck"]
    )

    @Parameter(
        title: "URL",
        description: "A web address, such as example.com or https://example.com/page.",
        requestValueDialog: "What link do you want to save?"
    )
    var url: String

    @Parameter(
        title: "Collection",
        description: "The collection to file the link in. Leave empty to keep an existing link's collection."
    )
    var collection: CollectionAppEntity?

    @Parameter(
        title: "Favorite",
        description: "Mark the link as a favorite. Leave empty to keep an existing link's favorite state."
    )
    var isFavorite: Bool?

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$url) to Tucked") {
            \.$collection
            \.$isFavorite
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity> & ProvidesDialog & ShowsSnippetView {
        let raw = url
        let collectionID = collection?.id
        let favorite = isFavorite
        let (entity, outcome) = try await MainActor.run {
            let (bookmark, outcome) = try IntentLibrary.shared().saveLink(raw, collectionID: collectionID, favorite: favorite)
            return (BookmarkAppEntity(bookmark), outcome)
        }
        return .result(value: entity, dialog: "\(outcome.dialog)", view: BookmarkCardSnippet(bookmark: entity))
    }
}

struct SaveSnippetIntent: AppIntent {
    static let title: LocalizedStringResource = "Save Snippet"
    static let description = IntentDescription(
        "Saves a piece of text to Tucked as a snippet, with an optional title and source link.",
        categoryName: "Save",
        searchKeywords: ["text", "quote", "note", "tuck"]
    )

    @Parameter(
        title: "Text",
        description: "The text to keep.",
        inputOptions: String.IntentInputOptions(multiline: true),
        requestValueDialog: "What text do you want to save?"
    )
    var text: String

    @Parameter(title: "Title", description: "A title. Leave empty to use the text's first line.")
    var snippetTitle: String?

    @Parameter(title: "Source URL", description: "The web page the text came from.")
    var sourceURL: URL?

    @Parameter(title: "Collection", description: "The collection to file the snippet in.")
    var collection: CollectionAppEntity?

    @Parameter(title: "Favorite", description: "Mark the snippet as a favorite.", default: false)
    var isFavorite: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$text) as a snippet in Tucked") {
            \.$snippetTitle
            \.$sourceURL
            \.$collection
            \.$isFavorite
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity> & ProvidesDialog & ShowsSnippetView {
        let text = text
        let title = snippetTitle
        let sourceURL = sourceURL
        let collectionID = collection?.id
        let favorite = isFavorite
        let entity = try await MainActor.run {
            let bookmark = try IntentLibrary.shared().saveSnippet(
                text: text, title: title, sourceURL: sourceURL,
                collectionID: collectionID, favorite: favorite
            )
            return BookmarkAppEntity(bookmark)
        }
        return .result(value: entity, dialog: "Saved to Tucked.", view: BookmarkCardSnippet(bookmark: entity))
    }
}

struct SetFavoriteIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Favorite"
    static let description = IntentDescription(
        "Marks a Tucked bookmark as a favorite, or removes it from favorites.",
        categoryName: "Organize",
        searchKeywords: ["star", "unstar", "favorite"]
    )

    @Parameter(title: "Bookmark", description: "The bookmark to change.")
    var bookmark: BookmarkAppEntity

    @Parameter(title: "Favorite", description: "On marks it as a favorite. Off removes it.", default: true)
    var isFavorite: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Set favorite of \(\.$bookmark) to \(\.$isFavorite)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity> & ProvidesDialog & ShowsSnippetView {
        let id = bookmark.id
        let value = isFavorite
        let entity = try await MainActor.run {
            BookmarkAppEntity(try IntentLibrary.shared().setFavorite(bookmarkID: id, value))
        }
        let dialog = value ? "Added to favorites." : "Removed from favorites."
        return .result(value: entity, dialog: "\(dialog)", view: BookmarkCardSnippet(bookmark: entity))
    }
}

struct MoveBookmarkIntent: AppIntent {
    static let title: LocalizedStringResource = "Move Bookmark to Collection"
    static let description = IntentDescription(
        "Moves a Tucked bookmark into a collection, or out of its collection when none is chosen.",
        categoryName: "Organize",
        searchKeywords: ["file", "folder", "collection", "move"]
    )

    @Parameter(title: "Bookmark", description: "The bookmark to move.")
    var bookmark: BookmarkAppEntity

    @Parameter(title: "Collection", description: "The collection to move it to. Leave empty to remove it from its collection.")
    var collection: CollectionAppEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Move \(\.$bookmark) to \(\.$collection)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<BookmarkAppEntity> & ProvidesDialog & ShowsSnippetView {
        let id = bookmark.id
        let collectionID = collection?.id
        let entity = try await MainActor.run {
            BookmarkAppEntity(try IntentLibrary.shared().move(bookmarkID: id, to: collectionID))
        }
        let dialog = entity.collection.map { "Moved to \($0.name)." } ?? "Removed from its collection."
        return .result(value: entity, dialog: "\(dialog)", view: BookmarkCardSnippet(bookmark: entity))
    }
}
