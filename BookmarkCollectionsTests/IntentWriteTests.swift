import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class IntentWriteTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    private func library(locked: Bool = false) -> IntentLibrary {
        IntentLibrary(context: context, isUnlocked: !locked, paywallEnabled: locked)
    }

    func testSaveLinkFixesUpSchemelessInput() throws {
        let (bookmark, outcome) = try library().saveLink("example.com", collectionID: nil, favorite: nil)

        XCTAssertEqual(bookmark.urlString, "https://example.com")
        XCTAssertEqual(bookmark.domain, "example.com")
        XCTAssertEqual(outcome, .saved)
    }

    func testSaveLinkTrimsWhitespace() throws {
        let (bookmark, _) = try library().saveLink("  https://x.com  \n", collectionID: nil, favorite: nil)

        XCTAssertEqual(bookmark.urlString, "https://x.com")
    }

    func testSaveLinkInvalidThrowsInvalidURL() {
        for raw in ["not a url", "", "mailto:a@b.com"] {
            XCTAssertThrowsError(try library().saveLink(raw, collectionID: nil, favorite: nil), raw) {
                XCTAssertEqual($0 as? IntentFailure, .invalidURL, raw)
            }
        }
    }

    func testSaveLinkReportsUpdatedAndRestored() throws {
        let lib = library()
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let (first, _) = try lib.saveLink("https://example.com/a", collectionID: reading.id, favorite: true)

        let (again, updated) = try lib.saveLink("example.com/a", collectionID: nil, favorite: nil)
        XCTAssertEqual(updated, .updated)
        XCTAssertTrue(again === first)
        XCTAssertTrue(again.collection === reading)
        XCTAssertTrue(again.isFavorite)

        try BookmarkRepository(context: context).softDelete(first)
        let (_, restored) = try lib.saveLink("https://example.com/a", collectionID: nil, favorite: nil)
        XCTAssertEqual(restored, .restored)
    }

    func testSaveLinkAtLimitThrowsLimitReached() throws {
        let lib = library(locked: true)
        for index in 0..<BookmarkLimit.freeBookmarkLimit {
            _ = try lib.saveLink("https://example.com/\(index)", collectionID: nil, favorite: nil)
        }

        XCTAssertThrowsError(try lib.saveLink("https://example.com/new", collectionID: nil, favorite: nil)) {
            XCTAssertEqual($0 as? IntentFailure, .limitReached)
        }
        // An update does not count against the limit.
        XCTAssertEqual(try lib.saveLink("https://example.com/0", collectionID: nil, favorite: true).1, .updated)
    }

    func testSaveSnippetAtLimitThrowsLimitReached() throws {
        let lib = library(locked: true)
        for index in 0..<BookmarkLimit.freeBookmarkLimit {
            _ = try lib.saveLink("https://example.com/\(index)", collectionID: nil, favorite: nil)
        }

        XCTAssertThrowsError(
            try lib.saveSnippet(text: "Keep this", title: nil, sourceURL: nil, collectionID: nil, favorite: false)
        ) { XCTAssertEqual($0 as? IntentFailure, .limitReached) }
    }

    func testSaveSnippetStoresTextSourceAndOrganization() throws {
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)

        let snippet = try library().saveSnippet(
            text: "  A line worth keeping.  ",
            title: nil,
            sourceURL: URL(string: "https://example.com/post"),
            collectionID: reading.id,
            favorite: true
        )

        XCTAssertEqual(snippet.kind, .text)
        XCTAssertEqual(snippet.snippetBody, "A line worth keeping.")
        XCTAssertEqual(snippet.title, "A line worth keeping.")
        XCTAssertEqual(snippet.domain, "example.com")
        XCTAssertTrue(snippet.collection === reading)
        XCTAssertTrue(snippet.isFavorite)
    }

    func testSetFavoriteOnDeletedThrowsBookmarkMissing() throws {
        let lib = library()
        let (bookmark, _) = try lib.saveLink("https://example.com/a", collectionID: nil, favorite: nil)
        try BookmarkRepository(context: context).softDelete(bookmark)

        XCTAssertThrowsError(try lib.setFavorite(bookmarkID: bookmark.id, true)) {
            XCTAssertEqual($0 as? IntentFailure, .bookmarkMissing)
        }
        XCTAssertThrowsError(try lib.move(bookmarkID: bookmark.id, to: nil)) {
            XCTAssertEqual($0 as? IntentFailure, .bookmarkMissing)
        }
        XCTAssertThrowsError(try lib.setFavorite(bookmarkID: UUID(), true)) {
            XCTAssertEqual($0 as? IntentFailure, .bookmarkMissing)
        }
        XCTAssertFalse(bookmark.isFavorite)
    }

    func testSetFavoriteChangesOnlyFavorite() throws {
        let lib = library()
        let (bookmark, _) = try lib.saveLink("https://example.com/a", collectionID: nil, favorite: nil)

        let updated = try lib.setFavorite(bookmarkID: bookmark.id, true)

        XCTAssertTrue(updated === bookmark)
        XCTAssertTrue(bookmark.isFavorite)
    }

    func testMoveToNilClearsCollection() throws {
        let lib = library()
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let (bookmark, _) = try lib.saveLink("https://example.com/a", collectionID: reading.id, favorite: nil)
        XCTAssertTrue(bookmark.collection === reading)

        let moved = try lib.move(bookmarkID: bookmark.id, to: nil)

        XCTAssertNil(moved.collection)
        XCTAssertTrue(try lib.move(bookmarkID: bookmark.id, to: reading.id).collection === reading)
    }

    func testUnknownCollectionThrowsCollectionMissing() throws {
        let lib = library()
        let (bookmark, _) = try lib.saveLink("https://example.com/a", collectionID: nil, favorite: nil)

        XCTAssertThrowsError(try lib.saveLink("https://example.com/b", collectionID: UUID(), favorite: nil)) {
            XCTAssertEqual($0 as? IntentFailure, .collectionMissing)
        }
        XCTAssertThrowsError(
            try lib.saveSnippet(text: "x", title: nil, sourceURL: nil, collectionID: UUID(), favorite: false)
        ) { XCTAssertEqual($0 as? IntentFailure, .collectionMissing) }
        XCTAssertThrowsError(try lib.move(bookmarkID: bookmark.id, to: UUID())) {
            XCTAssertEqual($0 as? IntentFailure, .collectionMissing)
        }
        XCTAssertEqual(lib.recent(kind: nil, limit: 10).count, 1)
    }

    func testOutcomeDialogCopy() {
        XCTAssertEqual(IntentSaveOutcome.saved.dialog, "Saved to Tucked.")
        XCTAssertEqual(IntentSaveOutcome.updated.dialog, "Already tucked. Updated it.")
        XCTAssertEqual(IntentSaveOutcome.restored.dialog, "Restored from Recently Deleted.")
    }
}
