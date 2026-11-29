import Foundation
import SwiftData

enum IntentSaveOutcome: Equatable, Sendable {
    case saved, updated, restored

    var dialog: String {
        switch self {
        case .saved: "Saved to Tucked."
        case .updated: "Already tucked. Updated it."
        case .restored: "Restored from Recently Deleted."
        }
    }
}

/// Writes go through `BookmarkRepository`, so intent saves follow the app's
/// rules: normalized-URL dedupe, restore from Recently Deleted, and the free
/// limit. Repository errors map to `IntentFailure` copy.
extension IntentLibrary {
    var repository: BookmarkRepository {
        BookmarkRepository(context: context, isUnlocked: isUnlocked, paywallEnabled: paywallEnabled)
    }

    func saveLink(_ raw: String, collectionID: UUID?, favorite: Bool?) throws -> (Bookmark, IntentSaveOutcome) {
        let collection = try resolveCollection(collectionID)
        let value = NormalizedURL.userEntered(raw)
        do {
            switch try repository.saveKeepingUnsetFields(url: value, collection: collection, favorite: favorite) {
            case let .created(bookmark): return (bookmark, .saved)
            case let .updated(bookmark): return (bookmark, .updated)
            case let .restored(bookmark): return (bookmark, .restored)
            }
        } catch is NormalizedURL.ValidationError {
            throw IntentFailure.invalidURL
        } catch BookmarkRepository.LimitError.limitReached {
            throw IntentFailure.limitReached
        }
    }

    func saveSnippet(
        text: String,
        title: String?,
        sourceURL: URL?,
        collectionID: UUID?,
        favorite: Bool
    ) throws -> Bookmark {
        let collection = try resolveCollection(collectionID)
        do {
            return try repository.saveSnippet(
                title: title ?? "",
                body: text,
                sourceURL: sourceURL?.absoluteString,
                collection: collection,
                favorite: favorite
            )
        } catch BookmarkRepository.LimitError.limitReached {
            throw IntentFailure.limitReached
        }
    }

    func setFavorite(bookmarkID: UUID, _ value: Bool) throws -> Bookmark {
        guard let bookmark = activeBookmark(id: bookmarkID) else { throw IntentFailure.bookmarkMissing }
        try repository.setFavorite(bookmark, to: value)
        return bookmark
    }

    func move(bookmarkID: UUID, to collectionID: UUID?) throws -> Bookmark {
        guard let bookmark = activeBookmark(id: bookmarkID) else { throw IntentFailure.bookmarkMissing }
        let collection = try resolveCollection(collectionID)
        try repository.move(bookmark, to: collection)
        return bookmark
    }

    /// nil stays nil; an id that no longer exists throws `collectionMissing`.
    private func resolveCollection(_ id: UUID?) throws -> BookmarkCollection? {
        guard let id else { return nil }
        guard let collection = collection(id: id) else { throw IntentFailure.collectionMissing }
        return collection
    }
}
