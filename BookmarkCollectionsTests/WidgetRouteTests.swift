import AppIntents
import SwiftData
import XCTest
@testable import BookmarkCollections

/// Chapter 1 routing spike: the route URL parser, bookmark resolution
/// against the live library, and the router's pending-slot policy.
@MainActor
final class WidgetRouteTests: XCTestCase {
    private let id = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    func testLinkCompletionReturnsToMainActorFromBackgroundQueue() async {
        for accepted in [true, false] {
            let result: Bool = await withCheckedContinuation { continuation in
                let callback = WidgetRouteResolution.linkCompletion { value in
                    MainActor.assertIsolated()
                    continuation.resume(returning: value)
                }
                DispatchQueue.global().async { callback(accepted) }
            }
            XCTAssertEqual(result, accepted)
        }
    }

    // MARK: - Parser (critique C12)

    func testControlTargetsOpenOnlyTheirIntendedLibraryAction() {
        let expected: [TuckedControlTarget: MenuBarRequest] = [
            .addLink: .addLink(prefilledURL: nil),
            .addPhotos: .addPhotos,
            .addScreenshots: .addScreenshots,
            .newSnippet: .newSnippet,
            .search: .search
        ]
        XCTAssertEqual(Set(TuckedControlTarget.allCases), Set(expected.keys))
        XCTAssertFalse(OpenTuckedIntent.isDiscoverable)
        XCTAssertEqual(OpenTuckedIntent.authenticationPolicy, .requiresLocalDeviceAuthentication)
        for (target, request) in expected {
            let route = OpenTuckedIntent(target: target).target.route
            XCTAssertEqual(route, .action(target))
            XCTAssertEqual(TuckedRoute(url: route.url), route)
            XCTAssertEqual(target.libraryRequest, request)
            XCTAssertNil(TuckedRoute(url: route.url.appendingPathComponent("extra")))
        }
    }

    func testHostIdentityAndRouteIsolation() throws {
        #if TUCKED_MAC_SCREENSHOTS
        let expectedID = "com.loweffortapps.BookmarkCollections.Screenshots"
        let expectedScheme = "com.loweffortapps.tucked.screenshots"
        #elseif os(macOS) && DEBUG
        let expectedID = "com.loweffortapps.BookmarkCollections.Testing"
        let expectedScheme = "com.loweffortapps.tucked.testing"
        #else
        let expectedID = "com.loweffortapps.BookmarkCollections"
        let expectedScheme = "com.loweffortapps.tucked"
        #endif
        XCTAssertEqual(Bundle.main.bundleIdentifier, expectedID)
        let types = try XCTUnwrap(Bundle.main.infoDictionary?["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertEqual(types.count, 1)
        XCTAssertEqual(types.first?["CFBundleURLSchemes"] as? [String], [expectedScheme])
        XCTAssertEqual(TuckedRoute.scheme, expectedScheme)
        XCTAssertEqual(ModelContainerFactory.appGroupIdentifier, "group." + expectedID)
        XCTAssertEqual(TuckedIdentity.appID, expectedID)
        for suffix in ["", ".testing", ".screenshots"] {
            let scheme = "com.loweffortapps.tucked" + suffix
            if scheme != expectedScheme {
                XCTAssertNil(TuckedRoute(url: try XCTUnwrap(URL(string: "\(scheme)://route/v1/search"))))
            }
        }
    }

    func testBuiltURLsRoundTrip() {
        XCTAssertEqual(TuckedRoute.action(.search).url.absoluteString, "\(TuckedRoute.scheme)://route/v1/search")
        XCTAssertEqual(TuckedRoute(url: TuckedRoute.action(.search).url), .action(.search))
        XCTAssertEqual(TuckedRoute.openLibrary.url.absoluteString, "\(TuckedRoute.scheme)://route/v1/open")
        XCTAssertEqual(TuckedRoute(url: TuckedRoute.openLibrary.url), .openLibrary)
        XCTAssertEqual(TuckedRoute.openLibrary.actionName, "open")
        XCTAssertEqual(TuckedRoute(url: TuckedRoute.bookmark(id).url), .bookmark(id))
    }

    func testParserRejectsEverythingElse() {
        let rejected = [
            "\(TuckedRoute.scheme)://route/v1/%61ddLink",
            "\(TuckedRoute.scheme)://route/v1/addLink?url=https://example.com",
            "\(TuckedRoute.scheme)://route/v1/open/",
            "\(TuckedRoute.scheme)://route/v1/open/extra",
            "\(TuckedRoute.scheme)://route/v1/open?q=1",
            "\(TuckedRoute.scheme)://route/v1/OPEN",
            "https://route/v1/search",
            "\(TuckedRoute.scheme.uppercased())://route/v1/search",
            "\(TuckedRoute.scheme)://other/v1/search",
            "\(TuckedRoute.scheme)://route/v2/search",
            "\(TuckedRoute.scheme)://route/search",
            "\(TuckedRoute.scheme)://route/v1/unknown",
            "\(TuckedRoute.scheme)://route/v1/search/",
            "\(TuckedRoute.scheme)://route/v1/search/extra",
            "\(TuckedRoute.scheme)://route/v1//search",
            "\(TuckedRoute.scheme)://route/v1/search?q=x",
            "\(TuckedRoute.scheme)://route/v1/search#top",
            "\(TuckedRoute.scheme)://user@route/v1/search",
            "\(TuckedRoute.scheme)://route:80/v1/search",
            "\(TuckedRoute.scheme)://route/v1/bookmark",
            "\(TuckedRoute.scheme)://route/v1/bookmark/",
            "\(TuckedRoute.scheme)://route/v1/bookmark/not-a-uuid",
            "\(TuckedRoute.scheme)://route/v1/bookmark/11111111-1111-1111-1111-11111111111",
            "\(TuckedRoute.scheme)://route/v1/bookmark/aaaaaaaa-1111-1111-1111-111111111111",
            "\(TuckedRoute.scheme)://route/v1/bookmark/11111111-1111-1111-1111-111111111111/x",
            "\(TuckedRoute.scheme)://route/v1/bookmark/https%3A%2F%2Fexample.com",
            "\(TuckedRoute.scheme)://route/v1/bookmark/11111111-1111-1111-1111-111111111111?url=https://example.com",
            "\(TuckedRoute.scheme):///v1/search",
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
        older.createdAt = Date(timeIntervalSince1970: 100)
        newer.createdAt = Date(timeIntervalSince1970: 200)
        guard case .snippet(let found) = WidgetRouteResolution.resolve(id, in: [newer, older]) else { return XCTFail() }
        XCTAssertTrue(found === older)
        older.deletedAt = .now
        guard case .snippet(let active) = WidgetRouteResolution.resolve(id, in: [newer, older]) else { return XCTFail() }
        XCTAssertTrue(active === newer)
    }

    // MARK: - Pending slot (C8)

    func testLatestPendingRouteWinsAndConsumesOnce() {
        let router = MenuBarRouter()
        router.request(.route(.action(.search), delivery: UUID()))
        let latest = MenuBarRequest.route(.bookmark(id), delivery: UUID())
        router.request(latest)

        XCTAssertEqual(router.consume(blocked: false), latest)
        XCTAssertNil(router.consume(blocked: false))
    }

    func testBlockedRouteIsDiscardedNotReplayed() {
        let router = MenuBarRouter()
        let routes = TuckedControlTarget.allCases.map(\.route) + [.openLibrary]
        for route in routes {
            router.request(.route(route, delivery: UUID()))
            XCTAssertNil(router.consume(blocked: true))
            XCTAssertNil(router.consume(blocked: false))
        }
    }

    func testSettingsFilePanelsAndSummariesBlockWithoutReplayingWidgetTaps() {
        let files = SettingsFilePresentation()
        let settings = SheetDestination.settings(files)
        let router = MenuBarRouter()
        func assertBlocked(_ sheet: SheetDestination) {
            router.request(.route(.bookmark(id), delivery: UUID()))
            XCTAssertNil(router.consume(blocked: sheet.blocksAppActions))
            XCTAssertNil(router.consume(blocked: false))
        }

        XCTAssertFalse(settings.blocksAppActions)
        files.isImporting = true
        assertBlocked(settings)
        files.isImporting = false
        files.importSummary = ImportSummary(newCount: 1)
        assertBlocked(settings)
        files.importSummary = nil
        XCTAssertFalse(settings.blocksAppActions)

        files.isPreparingExport = true
        assertBlocked(settings)
        files.isPreparingExport = false
        files.isExporting = true
        assertBlocked(settings)
        files.isExporting = false
        XCTAssertFalse(settings.blocksAppActions)
        assertBlocked(.dropSummary(ImportSummary()))
        assertBlocked(.paywall)
        assertBlocked(.snippetEditor(nil))
    }

    func testSequentialIdenticalRoutesAreEachDelivered() {
        let router = MenuBarRouter()
        let routes = TuckedControlTarget.allCases.map(\.route) + [.openLibrary]
        for route in routes {
            for _ in 0..<2 {
                let request = MenuBarRequest.route(route, delivery: UUID())
                router.request(request)
                XCTAssertEqual(router.consume(blocked: false), request)
                XCTAssertNil(router.consume(blocked: false))
            }
        }
    }

    private func bookmark(kind: Bookmark.Kind, url: String = "", id: UUID = UUID(), in context: ModelContext) -> Bookmark {
        let bookmark = Bookmark(id: id, urlString: url, normalizedURLString: url)
        bookmark.kind = kind
        context.insert(bookmark)
        return bookmark
    }
}
