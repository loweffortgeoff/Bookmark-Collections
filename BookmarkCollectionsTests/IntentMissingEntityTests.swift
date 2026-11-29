import SwiftData
import XCTest
@testable import BookmarkCollections

/// A saved shortcut can hold a bookmark or collection that was deleted
/// later. The query still resolves it, so the intent runs and shows
/// "That bookmark is no longer in Tucked." instead of a picker.
@MainActor
final class IntentMissingEntityTests: XCTestCase {
    private var container: ModelContainer!

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let original = LibraryStore.shared
        addTeardownBlock { @MainActor in LibraryStore.makeForTesting(original) }
        LibraryStore.makeForTesting(container)
    }

    func testDeletedAndPurgedBookmarksStillResolve() async throws {
        let context = container.mainContext
        let active = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        active.title = "Active"
        let deleted = Bookmark(urlString: "https://example.com/b", normalizedURLString: "https://example.com/b")
        deleted.deletedAt = .now
        context.insert(active)
        context.insert(deleted)
        try context.save()
        let purgedID = UUID()

        let entities = try await BookmarkEntityQuery().entities(for: [deleted.id, active.id, purgedID])

        XCTAssertEqual(entities.map(\.id), [deleted.id, active.id, purgedID])
        XCTAssertEqual(entities[1].title, "Active")
        XCTAssertEqual(entities[0].title, BookmarkAppEntity.missingTitle)
        XCTAssertEqual(entities[2].title, BookmarkAppEntity.missingTitle)
    }

    func testSetFavoriteOnResolvedDeletedBookmarkThrowsBookmarkMissing() async throws {
        let context = container.mainContext
        let deleted = Bookmark(urlString: "https://example.com/b", normalizedURLString: "https://example.com/b")
        deleted.deletedAt = .now
        context.insert(deleted)
        try context.save()
        let resolved = try await BookmarkEntityQuery().entities(for: [deleted.id])
        let entity = try XCTUnwrap(resolved.first)

        XCTAssertThrowsError(try IntentLibrary(context: context).setFavorite(bookmarkID: entity.id, true)) {
            XCTAssertEqual($0 as? IntentFailure, .bookmarkMissing)
        }
        XCTAssertFalse(deleted.isFavorite)
    }

    func testDeletedCollectionStillResolves() async throws {
        let context = container.mainContext
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        try context.save()
        let goneID = UUID()

        let entities = try await CollectionEntityQuery().entities(for: [goneID, reading.id])

        XCTAssertEqual(entities.map(\.id), [goneID, reading.id])
        XCTAssertEqual(entities[0].name, CollectionAppEntity.missingName)
        XCTAssertEqual(entities[1].name, "Reading")
    }
}
