import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class CollectionRepositoryTests: XCTestCase {
    func testCreateRenameAndReorderCollections() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = CollectionRepository(context: container.mainContext)
        let first = try repository.create(name: "First")
        let second = try repository.create(name: "Second")
        let third = try repository.create(name: "Third")
        let previousModifiedAt = first.modifiedAt

        try repository.rename(first, to: "Renamed")
        try repository.move(third, to: 0)

        let collections = try orderedCollections(in: container)
        XCTAssertEqual(first.name, "Renamed")
        XCTAssertGreaterThanOrEqual(first.modifiedAt, previousModifiedAt)
        XCTAssertEqual(collections.map(\.id), [third.id, first.id, second.id])
        XCTAssertEqual(collections.map(\.sortPosition), [0, 1, 2])
    }

    func testDeletingCollectionLeavesBookmarksUnfiledAndNormalizesOrder() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = CollectionRepository(context: container.mainContext)
        let deletedCollection = try repository.create(name: "Delete Me")
        let remainingCollection = try repository.create(name: "Keep Me")
        let bookmark = Bookmark(
            urlString: "https://example.com",
            normalizedURLString: "https://example.com/"
        )
        bookmark.collection = deletedCollection
        container.mainContext.insert(bookmark)
        try container.mainContext.save()

        try repository.delete(deletedCollection)

        XCTAssertNil(bookmark.collection)
        let collections = try orderedCollections(in: container)
        XCTAssertEqual(collections.map(\.id), [remainingCollection.id])
        XCTAssertEqual(collections.map(\.sortPosition), [0])
    }

    func testFavoriteStateSurvivesMovingBetweenCollections() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let collectionRepository = CollectionRepository(context: container.mainContext)
        let bookmarkRepository = BookmarkRepository(context: container.mainContext)
        let first = try collectionRepository.create(name: "First")
        let second = try collectionRepository.create(name: "Second")
        let bookmark = try createdBookmark(
            from: bookmarkRepository.save(
                url: "https://example.com/favorite",
                collection: first,
                favorite: true
            )
        )

        try bookmarkRepository.move(bookmark, to: second)

        XCTAssertEqual(bookmark.collection?.id, second.id)
        XCTAssertTrue(bookmark.isFavorite)
    }

    func testCreateEditAndClearCollectionIcon() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = CollectionRepository(context: container.mainContext)

        let defaultCollection = try repository.create(name: "Reading")
        XCTAssertNil(defaultCollection.symbolName)
        XCTAssertEqual(defaultCollection.resolvedSymbolName, "folder")

        let customCollection = try repository.create(name: "Dev Work", symbolName: "terminal")
        XCTAssertEqual(customCollection.symbolName, "terminal")
        XCTAssertEqual(customCollection.resolvedSymbolName, "terminal")

        let previousModifiedAt = customCollection.modifiedAt
        try repository.update(customCollection, name: "Engineering", symbolName: "hammer")
        XCTAssertEqual(customCollection.name, "Engineering")
        XCTAssertEqual(customCollection.symbolName, "hammer")
        XCTAssertEqual(customCollection.resolvedSymbolName, "hammer")
        XCTAssertGreaterThanOrEqual(customCollection.modifiedAt, previousModifiedAt)

        try repository.update(customCollection, name: "Engineering", symbolName: "folder")
        XCTAssertNil(customCollection.symbolName)
        XCTAssertEqual(customCollection.resolvedSymbolName, "folder")

        try repository.update(customCollection, name: "Engineering", symbolName: "  ")
        XCTAssertNil(customCollection.symbolName)
        XCTAssertEqual(customCollection.resolvedSymbolName, "folder")
    }

    func testCollectionIconAndFavoritePersistAcrossStoreReopen() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("TuckedPersist-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let storeURL = directory.appendingPathComponent("library.store")
        let collectionID: UUID
        let bookmarkID: UUID
        do {
            let config = ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
            let container = try ModelContainer(for: Bookmark.self, BookmarkCollection.self, configurations: config)
            let collections = CollectionRepository(context: container.mainContext)
            let bookmarks = BookmarkRepository(context: container.mainContext)
            let dev = try collections.create(name: "Dev Work", symbolName: "laptopcomputer")
            let saved = try createdBookmark(from: bookmarks.save(url: "https://example.com/persist", collection: dev, favorite: false))
            try bookmarks.setFavorite(saved, to: true)
            collectionID = dev.id
            bookmarkID = saved.id
        }

        do {
            let config = ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
            let container = try ModelContainer(for: Bookmark.self, BookmarkCollection.self, configurations: config)
            let fetchedCollections = try container.mainContext.fetch(FetchDescriptor<BookmarkCollection>())
            let dev = try XCTUnwrap(fetchedCollections.first { $0.id == collectionID })
            XCTAssertEqual(dev.symbolName, "laptopcomputer")
            XCTAssertEqual(dev.resolvedSymbolName, "laptopcomputer")

            let fetchedBookmarks = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
            let bookmark = try XCTUnwrap(fetchedBookmarks.first { $0.id == bookmarkID })
            XCTAssertTrue(bookmark.isFavorite)
            XCTAssertEqual(bookmark.collection?.id, collectionID)

            try BookmarkRepository(context: container.mainContext).setFavorite(bookmark, to: false)
        }

        do {
            let config = ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
            let container = try ModelContainer(for: Bookmark.self, BookmarkCollection.self, configurations: config)
            let fetchedBookmarks = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
            let bookmark = try XCTUnwrap(fetchedBookmarks.first { $0.id == bookmarkID })
            XCTAssertFalse(bookmark.isFavorite)
        }
    }

    func testCollectionIconRoundTripsThroughJSONBackupAndLegacyBackupDefaultsToNil() async throws {
        let sourceContainer = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repo = CollectionRepository(context: sourceContainer.mainContext)
        let work = try repo.create(name: "Dev Work", symbolName: "terminal")
        let plain = try repo.create(name: "Plain")

        let exported = try await LibraryExportService(context: sourceContainer.mainContext).exportJSON()

        let restoredContainer = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: restoredContainer.mainContext).importJSON(exported)
        let restored = try orderedCollections(in: restoredContainer)
        XCTAssertEqual(restored.first(where: { $0.id == work.id })?.symbolName, "terminal")
        XCTAssertNil(restored.first(where: { $0.id == plain.id })?.symbolName)

        // Legacy backup JSON without `symbolName` key decodes cleanly as nil.
        let legacyJSON = """
        {
          "version": 1,
          "exportedAt": "2026-12-01T12:00:00Z",
          "collections": [
            {
              "id": "\(UUID().uuidString)",
              "name": "Legacy",
              "sortPosition": 0,
              "createdAt": "2026-12-01T12:00:00Z",
              "modifiedAt": "2026-12-01T12:00:00Z"
            }
          ],
          "bookmarks": []
        }
        """
        let legacyContainer = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: legacyContainer.mainContext).importJSON(Data(legacyJSON.utf8))
        let legacyCollections = try orderedCollections(in: legacyContainer)
        XCTAssertEqual(legacyCollections.count, 1)
        XCTAssertNil(legacyCollections[0].symbolName)
        XCTAssertEqual(legacyCollections[0].resolvedSymbolName, "folder")
    }

    func testCollectionSymbolCatalogFiltersByCategoryAndSearch() {
        XCTAssertFalse(CollectionSymbolCatalog.all.isEmpty)
        XCTAssertEqual(CollectionSymbolCatalog.items(in: nil, searchText: "").count, CollectionSymbolCatalog.all.count)

        let workItems = CollectionSymbolCatalog.items(in: .work, searchText: "")
        XCTAssertTrue(workItems.contains { $0.name == "terminal" })
        XCTAssertFalse(workItems.contains { $0.name == "airplane" })

        let searchItems = CollectionSymbolCatalog.items(in: .work, searchText: "flight")
        XCTAssertTrue(searchItems.contains { $0.name == "airplane" })
    }

    private func orderedCollections(in container: ModelContainer) throws -> [BookmarkCollection] {
        try container.mainContext.fetch(
            FetchDescriptor(sortBy: [SortDescriptor(\BookmarkCollection.sortPosition)])
        )
    }

    private func createdBookmark(from result: SaveResult) throws -> Bookmark {
        guard case let .created(bookmark) = result else {
            throw TestError.unexpectedSaveResult
        }
        return bookmark
    }

    private enum TestError: Error {
        case unexpectedSaveResult
    }
}

