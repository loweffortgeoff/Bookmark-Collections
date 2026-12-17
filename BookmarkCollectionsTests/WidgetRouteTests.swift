import SwiftData
import XCTest
@testable import BookmarkCollections

/// Chapter 1 routing spike: the route URL parser, bookmark resolution
/// against the live library, and the router's pending-slot policy.
@MainActor
final class WidgetRouteTests: XCTestCase {
    private let id = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    // MARK: - Parser (critique C12)

    func testBuiltURLsRoundTrip() {
        XCTAssertEqual(TuckedRoute.search.url.absoluteString, "com.loweffortapps.tucked://route/v1/search")
        XCTAssertEqual(TuckedRoute(url: TuckedRoute.search.url), .search)
        XCTAssertEqual(TuckedRoute(url: TuckedRoute.bookmark(id).url), .bookmark(id))
    }

    func testParserRejectsEverythingElse() {
        let rejected = [
            "https://route/v1/search",
            "COM.LOWEFFORTAPPS.TUCKED://route/v1/search",
            "com.loweffortapps.tucked://other/v1/search",
            "com.loweffortapps.tucked://route/v2/search",
            "com.loweffortapps.tucked://route/search",
            "com.loweffortapps.tucked://route/v1/unknown",
            "com.loweffortapps.tucked://route/v1/search/",
            "com.loweffortapps.tucked://route/v1/search/extra",
            "com.loweffortapps.tucked://route/v1//search",
            "com.loweffortapps.tucked://route/v1/search?q=x",
            "com.loweffortapps.tucked://route/v1/search#top",
            "com.loweffortapps.tucked://user@route/v1/search",
            "com.loweffortapps.tucked://route:80/v1/search",
            "com.loweffortapps.tucked://route/v1/bookmark",
            "com.loweffortapps.tucked://route/v1/bookmark/",
            "com.loweffortapps.tucked://route/v1/bookmark/not-a-uuid",
            "com.loweffortapps.tucked://route/v1/bookmark/11111111-1111-1111-1111-11111111111",
            "com.loweffortapps.tucked://route/v1/bookmark/aaaaaaaa-1111-1111-1111-111111111111",
            "com.loweffortapps.tucked://route/v1/bookmark/11111111-1111-1111-1111-111111111111/x",
            "com.loweffortapps.tucked://route/v1/bookmark/https%3A%2F%2Fexample.com",
            "com.loweffortapps.tucked://route/v1/bookmark/11111111-1111-1111-1111-111111111111?url=https://example.com",
            "com.loweffortapps.tucked:///v1/search",
            "file:///etc/passwd",
            "javascript:alert(1)"
        ]
        for string in rejected {
            guard let url = URL(string: string) else { continue }
            XCTAssertNil(TuckedRoute(url: url), string)
        }
    }

    // MARK: - Resolution against the live library (C9, C10)

    func testResolvesEachKindAndRejectsDeletedOrMissing() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let image = bookmark(kind: .image, in: context)
        let snippet = bookmark(kind: .text, in: context)
        let link = bookmark(kind: .link, url: "https://example.com/a", in: context)
        let unsafe = bookmark(kind: .link, url: "javascript:alert(1)", in: context)
        let deleted = bookmark(kind: .image, in: context)
        deleted.deletedAt = .now
        let all = [image, snippet, link, unsafe, deleted]

        guard case .image(let found) = WidgetRouteResolution.resolve(image.id, in: all) else { return XCTFail() }
        XCTAssertTrue(found === image)
        guard case .snippet = WidgetRouteResolution.resolve(snippet.id, in: all) else { return XCTFail() }
        guard case let .link(_, url) = WidgetRouteResolution.resolve(link.id, in: all) else { return XCTFail() }
        XCTAssertEqual(url.absoluteString, "https://example.com/a")
        guard case .invalidLink = WidgetRouteResolution.resolve(unsafe.id, in: all) else { return XCTFail() }
        guard case .unavailable = WidgetRouteResolution.resolve(deleted.id, in: all) else { return XCTFail() }
        guard case .unavailable = WidgetRouteResolution.resolve(UUID(), in: all) else { return XCTFail() }

        // Restoring the same UUID makes it resolve again.
        deleted.deletedAt = nil
        guard case .image = WidgetRouteResolution.resolve(deleted.id, in: all) else { return XCTFail() }
        // Resolution never marks anything opened.
        XCTAssertTrue(all.allSatisfy { $0.lastOpenedAt == nil })
    }

    func testDuplicateIDResolvesToOldestActiveRow() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let older = bookmark(kind: .text, id: id, in: context)
        let newer = bookmark(kind: .text, id: id, in: context)
        guard case .snippet(let found) = WidgetRouteResolution.resolve(id, in: [older, newer]) else { return XCTFail() }
        XCTAssertTrue(found === older)
        older.deletedAt = .now
        guard case .snippet(let active) = WidgetRouteResolution.resolve(id, in: [older, newer]) else { return XCTFail() }
        XCTAssertTrue(active === newer)
    }

    // MARK: - Pending slot (C8)

    func testLatestPendingRouteWinsAndConsumesOnce() {
        let router = MenuBarRouter()
        router.request(.route(.search, delivery: UUID()))
        let latest = MenuBarRequest.route(.bookmark(id), delivery: UUID())
        router.request(latest)

        XCTAssertEqual(router.consume(blocked: false), latest)
        XCTAssertNil(router.consume(blocked: false))
    }

    func testBlockedRouteIsDiscardedNotReplayed() {
        let router = MenuBarRouter()
        router.request(.route(.search, delivery: UUID()))

        XCTAssertNil(router.consume(blocked: true))
        // The blocker is dismissed: nothing fires later.
        XCTAssertNil(router.consume(blocked: false))
    }

    func testSequentialIdenticalRoutesAreEachDelivered() {
        let router = MenuBarRouter()
        for _ in 0..<2 {
            let request = MenuBarRequest.route(.search, delivery: UUID())
            router.request(request)
            XCTAssertEqual(router.consume(blocked: false), request)
        }
    }

    private func bookmark(kind: Bookmark.Kind, url: String = "", id: UUID = UUID(), in context: ModelContext) -> Bookmark {
        let bookmark = Bookmark(id: id, urlString: url, normalizedURLString: url)
        bookmark.kind = kind
        context.insert(bookmark)
        return bookmark
    }
}
