import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class IntentLibraryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private var library: IntentLibrary { IntentLibrary(context: context, now: now) }

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    func testActiveBookmarkSkipsDeletedRow() throws {
        let bookmark = insertLink("gone", age: 10)
        bookmark.deletedAt = now
        try context.save()

        XCTAssertNil(library.activeBookmark(id: bookmark.id))
        XCTAssertTrue(library.activeBookmarks(ids: [bookmark.id]).isEmpty)
    }

    func testCloneIDsCollapseToOldestActiveRow() throws {
        let sharedID = UUID()
        let older = insertLink("older", age: 20, id: sharedID)
        let newer = insertLink("newer", age: 10, id: sharedID)
        older.title = "Older"
        newer.title = "Newer"
        try context.save()

        let found = library.activeBookmarks(ids: [sharedID])
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found.first === older)
        XCTAssertTrue(library.activeBookmark(id: sharedID) === older)
        XCTAssertEqual(library.recent(kind: nil, limit: 10).count, 1)
    }

    func testRealClonePairWithOneDeletedCopyReturnsTheActiveCopy() throws {
        // Real pre-F1 clones share both id and createdAt.
        let sharedID = UUID()
        let deletedCopy = insertLink("clone", age: 10, id: sharedID)
        let activeCopy = insertLink("clone", age: 10, id: sharedID)
        deletedCopy.deletedAt = now
        try context.save()

        XCTAssertTrue(library.activeBookmark(id: sharedID) === activeCopy)
        let found = library.activeBookmarks(ids: [sharedID])
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found.first === activeCopy)
    }

    func testActiveBookmarksKeepInputOrderAndSkipMissingIDs() throws {
        let first = insertLink("a", age: 30)
        let second = insertLink("b", age: 20)
        try context.save()

        let found = library.activeBookmarks(ids: [second.id, UUID(), first.id, second.id])

        XCTAssertEqual(found.map(\.id), [second.id, first.id])
    }

    func testSearchMatchesCollectionNameAndSnippetBody() throws {
        let reading = BookmarkCollection(name: "Weekend Reading", sortPosition: 0)
        context.insert(reading)
        let filed = insertLink("filed", age: 30)
        filed.collection = reading
        let snippet = insertSnippet("A quote about lighthouses", age: 20)
        _ = insertLink("other", age: 10)
        try context.save()

        XCTAssertEqual(library.search("weekend").map(\.id), [filed.id])
        XCTAssertEqual(library.search("LIGHTHOUSE").map(\.id), [snippet.id])
        XCTAssertEqual(library.search("  ").count, 3)
        // Newest first.
        XCTAssertEqual(library.search("").first?.title, "other")
    }

    func testSearchSkipsDeletedRows() throws {
        let gone = insertLink("lighthouse", age: 10)
        gone.deletedAt = now
        try context.save()

        XCTAssertTrue(library.search("lighthouse").isEmpty)
    }

    func testFindFiltersKindCollectionAndFavorites() throws {
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let favoriteLink = insertLink("fav-link", age: 40)
        favoriteLink.isFavorite = true
        favoriteLink.collection = reading
        let plainLink = insertLink("plain-link", age: 30)
        plainLink.collection = reading
        let favoriteSnippet = insertSnippet("Favorite snippet", age: 20)
        favoriteSnippet.isFavorite = true
        try context.save()

        let favoriteLinks = library.find(
            query: "", kind: .link, collectionID: nil, favoritesOnly: true, sort: .dateAdded, limit: 10
        )
        XCTAssertEqual(favoriteLinks.map(\.id), [favoriteLink.id])

        let inReading = library.find(
            query: "", kind: nil, collectionID: reading.id, favoritesOnly: false, sort: .dateAdded, limit: 10
        )
        XCTAssertEqual(inReading.map(\.id), [plainLink.id, favoriteLink.id])

        let snippets = library.find(
            query: "", kind: .text, collectionID: nil, favoritesOnly: false, sort: .dateAdded, limit: 10
        )
        XCTAssertEqual(snippets.map(\.id), [favoriteSnippet.id])

        let queried = library.find(
            query: "plain", kind: nil, collectionID: nil, favoritesOnly: false, sort: .dateAdded, limit: 10
        )
        XCTAssertEqual(queried.map(\.id), [plainLink.id])
    }

    func testFindLastOpenedSortPutsNeverOpenedLast() throws {
        let never = insertLink("never", age: 5)
        let openedLongAgo = insertLink("long-ago", age: 50)
        openedLongAgo.lastOpenedAt = now.addingTimeInterval(-1_000)
        let openedRecently = insertLink("recent", age: 40)
        openedRecently.lastOpenedAt = now.addingTimeInterval(-10)
        try context.save()

        let sorted = library.find(
            query: "", kind: nil, collectionID: nil, favoritesOnly: false, sort: .lastOpened, limit: 10
        )

        XCTAssertEqual(sorted.map(\.id), [openedRecently.id, openedLongAgo.id, never.id])
    }

    func testFindTitleAndDateModifiedSorts() throws {
        let banana = insertLink("b", age: 30)
        banana.title = "banana"
        banana.modifiedAt = now.addingTimeInterval(-1)
        let apple = insertLink("a", age: 20)
        apple.title = "Apple"
        apple.modifiedAt = now.addingTimeInterval(-100)
        try context.save()

        let byTitle = library.find(
            query: "", kind: nil, collectionID: nil, favoritesOnly: false, sort: .title, limit: 10
        )
        XCTAssertEqual(byTitle.map(\.id), [apple.id, banana.id])

        let byModified = library.find(
            query: "", kind: nil, collectionID: nil, favoritesOnly: false, sort: .dateModified, limit: 10
        )
        XCTAssertEqual(byModified.map(\.id), [banana.id, apple.id])
    }

    func testLimitClampsToFifty() throws {
        for index in 0..<60 {
            insertLink("item-\(index)", age: TimeInterval(index))
        }
        try context.save()

        XCTAssertEqual(library.recent(kind: nil, limit: 500).count, 50)
        XCTAssertEqual(library.recent(kind: nil, limit: 0).count, 1)
        XCTAssertEqual(
            library.find(query: "", kind: nil, collectionID: nil, favoritesOnly: false, sort: .title, limit: 500).count,
            50
        )
    }

    func testRecentAndFavoritesAreNewestFirst() throws {
        let old = insertLink("old", age: 100)
        old.isFavorite = true
        let young = insertLink("young", age: 1)
        young.isFavorite = true
        let image = insertLink("image", age: 50)
        image.kind = .image
        try context.save()

        XCTAssertEqual(library.recent(kind: nil, limit: 5).map(\.id), [young.id, image.id, old.id])
        XCTAssertEqual(library.recent(kind: .image, limit: 5).map(\.id), [image.id])
        XCTAssertEqual(library.favorites(limit: 5).map(\.id), [young.id, old.id])
    }

    func testCollectionsInSortOrderWithActiveCounts() throws {
        let second = BookmarkCollection(name: "Second", sortPosition: 1)
        let first = BookmarkCollection(name: "First", sortPosition: 0)
        context.insert(second)
        context.insert(first)
        let active = insertLink("active", age: 10)
        active.collection = first
        let deleted = insertLink("deleted", age: 10)
        deleted.collection = first
        deleted.deletedAt = now
        try context.save()

        XCTAssertEqual(library.collections().map(\.name), ["First", "Second"])
        XCTAssertTrue(library.collection(id: second.id) === second)
        XCTAssertNil(library.collection(id: UUID()))
        XCTAssertEqual(library.activeCount(in: first), 1)
        XCTAssertEqual(library.activeCount(in: second), 0)
    }

    func testEmptyLibraryReturnsEmptyLists() {
        XCTAssertTrue(library.search("anything").isEmpty)
        XCTAssertTrue(library.recent(kind: nil, limit: 5).isEmpty)
        XCTAssertTrue(library.favorites(limit: 5).isEmpty)
        XCTAssertTrue(library.collections().isEmpty)
        XCTAssertTrue(
            library.find(query: "", kind: nil, collectionID: nil, favoritesOnly: false, sort: .dateAdded, limit: 10)
                .isEmpty
        )
    }

    // MARK: - Fixtures

    @discardableResult
    private func insertLink(_ slug: String, age: TimeInterval, id: UUID = UUID()) -> Bookmark {
        let created = now.addingTimeInterval(-age)
        let bookmark = Bookmark(
            id: id,
            urlString: "https://example.com/\(slug)",
            normalizedURLString: "https://example.com/\(slug)",
            createdAt: created
        )
        bookmark.title = slug
        bookmark.domain = "example.com"
        context.insert(bookmark)
        return bookmark
    }

    private func insertSnippet(_ body: String, age: TimeInterval) -> Bookmark {
        let bookmark = Bookmark(urlString: "", normalizedURLString: "", createdAt: now.addingTimeInterval(-age))
        bookmark.kind = .text
        bookmark.snippetBody = body
        bookmark.title = "Snippet"
        context.insert(bookmark)
        return bookmark
    }
}
