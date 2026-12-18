import SwiftData
import XCTest
@testable import BookmarkCollections

final class MyTucksTests: XCTestCase {
    func testSourcesAndLimits() throws {
        let now = Date()
        let folder = BookmarkCollection(name: "Old", sortPosition: 0)
        let items = (0..<10).map {
            Bookmark(urlString: "", normalizedURLString: "", createdAt: now.addingTimeInterval(Double(-$0)))
        }
        items[9].collection = folder
        items[8].isFavorite = true
        items[0].deletedAt = now
        func cache() -> MyTucksCache { MyTucksCache.project(items, [folder], now: now) }
        XCTAssertEqual(cache().recent, items[1...6].map(\.id))
        XCTAssertEqual(cache().favorites, [items[8].id])
        folder.name = "New"
        let result = cache()
        XCTAssertEqual(result.collections[folder.id]?.name, "New")
        XCTAssertEqual(result.collections[folder.id]?.ids, [items[9].id])
        XCTAssertEqual(result.rows(.collection, folder.id, limit: 6, previews: false)?.first?.title, nil)
        XCTAssertNil(result.rows(.collection, UUID(), limit: 6, previews: true))
        items[0].deletedAt = nil
        for n in [1,3,6] {
            XCTAssertEqual(cache().rows(.recent, nil, limit: n, previews: false)?.map(\.id), items.prefix(n).map(\.id))
        }
    }

    func testForgottenBoundaryAndTieBreak() {
        let now = Date()
        let date = now.addingTimeInterval(-UntuckRules.forgottenAge)
        let items = (0..<4).map { _ in Bookmark(urlString: "", normalizedURLString: "", createdAt: date) }
        items[2].lastOpenedAt = now
        items[3].deletedAt = now
        XCTAssertTrue(MyTucksCache.project(items, [], now: now.addingTimeInterval(-1)).forgotten.isEmpty)
        XCTAssertEqual(MyTucksCache.project(items, [], now: now).forgotten,
                       items.prefix(2).map(\.id).sorted { $0.uuidString < $1.uuidString })
    }
}

extension MyTucksTests {
    func testPrivateAndPreviewInstancesAreIndependent() throws {
        let item = Bookmark(urlString: "https://example.org/private", normalizedURLString: "")
        item.title = "Private title"
        item.snippetBody = "Private body"
        item.recognizedText = "Private OCR"
        item.isFavorite = true
        var cache = MyTucksCache.project([item], [], now: .now)
        XCTAssertEqual(cache.items.count, 1)
        cache.items[item.id]?.thumbnail = Data([1, 2])
        let hidden = try XCTUnwrap(cache.rows(.recent, nil, limit: 1, previews: false)?.first)
        let shown = try XCTUnwrap(cache.rows(.favorites, nil, limit: 1, previews: true)?.first)
        XCTAssertNil(hidden.title)
        XCTAssertNil(hidden.thumbnail)
        XCTAssertEqual(shown.title, item.title)
        XCTAssertNotNil(shown.thumbnail)
        let json = String(decoding: try JSONEncoder().encode(cache), as: UTF8.self)
        for excluded in ["example.org", "Private body", "Private OCR"] {
            XCTAssertFalse(json.contains(excluded))
        }
    }

    func testCacheReplacementAndFailures() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("cache")
        XCTAssertNil(MyTucksCache.read(from: file))
        try Data([0]).write(to: file)
        XCTAssertNil(MyTucksCache.read(from: file))
        var cache = MyTucksCache()
        cache.version = 42
        try cache.publish(to: file)
        XCTAssertNil(MyTucksCache.read(from: file))
        cache.version = 1
        try cache.publish(to: file)
        try Data([1]).write(to: directory.appendingPathComponent("unfinished"))
        XCTAssertEqual(MyTucksCache.read(from: file)?.recent, [])
        cache = MyTucksCache.project([Bookmark(urlString: "", normalizedURLString: "")], [], now: .now)
        try cache.publish(to: file)
        XCTAssertEqual(MyTucksCache.read(from: file)?.recent, cache.recent)
    }
}

extension MyTucksTests {
    func testEmptySourceRoutes() {
        for route in [TuckedRoute.recent, .favorites, .forgotten, .collection(UUID())] {
            XCTAssertEqual(TuckedRoute(url: route.url), route)
            XCTAssertNil(TuckedRoute(url: route.url.appendingPathComponent("extra")))
        }
    }
}

extension MyTucksTests {
    @MainActor
    func testStaleLinkAfterOfflineDeleteAndRestore() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: container.mainContext, isUnlocked: true)
        guard case let .created(item) = try repository.save(url: "https://example.org/old", favorite: true)
        else { return XCTFail("Expected a new link") }

        func snapshot() -> MyTucksCache { .project([item], [], now: .now) }
        let staleID = try XCTUnwrap(snapshot().favorites.first)
        try repository.softDelete(item)
        XCTAssertEqual(snapshot().rows(.favorites, nil, limit: 3, previews: true)?.count, 0)
        guard case .unavailable = WidgetRouteResolution.resolve(staleID, in: [item])
        else { return XCTFail("A deleted link must never reach the browser") }
        XCTAssertNil(item.lastOpenedAt)

        try repository.restore(item)
        XCTAssertEqual(snapshot().favorites, [staleID])
        item.urlString = "https://example.org/new"
        guard case let .link(_, destination) = WidgetRouteResolution.resolve(staleID, in: [item])
        else { return XCTFail("Restored link should be available") }
        XCTAssertEqual(destination.absoluteString, item.urlString)
    }

    func testUnavailableCacheRecoversAndCorruptThumbnailKeepsItem() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = directory.appendingPathComponent("snapshot")
        defer { try? FileManager.default.removeItem(at: directory) }
        let item = Bookmark(urlString: "", normalizedURLString: "")
        item.kind = .image
        item.previewImageData = Data([1, 2, 3])
        let cache = MyTucksCache.project([item], [], now: .now)
        XCTAssertThrowsError(try cache.publish(to: file))
        XCTAssertNil(MyTucksCache.read(from: file))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        try cache.publish(to: file)
        let recovered = try XCTUnwrap(MyTucksCache.read(from: file))
        let row = try XCTUnwrap(recovered.rows(.recent, nil, limit: 1, previews: true)?.first)
        XCTAssertEqual(row.id, item.id)
        XCTAssertEqual(row.kind, "image")
        XCTAssertNil(row.thumbnail)
        XCTAssertEqual(item.previewImageData, Data([1, 2, 3]))
    }

    /// Share Extension saves go through their own context. The app's next refresh
    /// must list the new item first in Recently Added, without a thumbnail when
    /// the share carried none. The widget keeps the old snapshot until that refresh.
    @MainActor
    func testShareExtensionSaveAppearsInNextRefreshWithoutThumbnail() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        func refresh() throws -> MyTucksCache {
            let context = ModelContext(container)
            let bookmarks = try context.fetch(FetchDescriptor<Bookmark>(predicate: #Predicate { $0.deletedAt == nil }))
            return .project(bookmarks, try context.fetch(FetchDescriptor<BookmarkCollection>()), now: .now)
        }
        let app = BookmarkRepository(context: ModelContext(container), isUnlocked: true)
        _ = try app.save(url: "https://example.org/older")
        let before = try refresh()

        let shareExtension = BookmarkRepository(context: ModelContext(container), isUnlocked: true)
        guard case let .created(shared) = try shareExtension.saveSharedLink(
            url: "https://example.org/shared", collection: nil, favorite: false,
            preserveOrganization: true, suggestedTitle: nil, faviconData: nil,
            previewImageData: nil, metadataWasFetched: false
        ) else { return XCTFail("Expected a new link") }

        XCTAssertFalse(before.recent.contains(shared.id))
        let after = try refresh()
        XCTAssertEqual(after.recent.first, shared.id)
        let row = try XCTUnwrap(after.rows(.recent, nil, limit: 1, previews: true)?.first)
        XCTAssertEqual(row.title, "example.org")
        XCTAssertNil(row.thumbnail)
    }
}
