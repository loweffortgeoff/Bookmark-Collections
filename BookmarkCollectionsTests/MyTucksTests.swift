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
