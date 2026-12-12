import CoreSpotlight
import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class SpotlightIndexerTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    /// The OCR backfill saves once per image. A paused sync must hold every
    /// request and run one reindex only after the last resume.
    func testPausedSyncHoldsRequestsUntilLastResume() {
        let sync = SpotlightSync()
        sync.pause()
        sync.start()
        sync.schedule()
        XCTAssertTrue(sync.requestedWhilePaused)

        sync.pause()
        sync.resume()
        XCTAssertTrue(sync.requestedWhilePaused, "A nested resume must not release the hold")

        sync.resume()
        XCTAssertFalse(sync.requestedWhilePaused)

        sync.resume()
        XCTAssertFalse(sync.requestedWhilePaused, "An extra resume is ignored")
    }

    func testItemsSkipDeletedAndCollapseClones() throws {
        let sharedID = UUID()
        let older = link("older", id: sharedID, createdAt: Date(timeIntervalSince1970: 100))
        older.title = "Older copy"
        let newer = link("newer", id: sharedID, createdAt: Date(timeIntervalSince1970: 200))
        newer.title = "Newer copy"
        let deleted = link("deleted", createdAt: Date(timeIntervalSince1970: 300))
        deleted.deletedAt = Date()
        let other = link("other", createdAt: Date(timeIntervalSince1970: 400))
        try context.save()

        let items = SpotlightIndexer.items(for: [newer, deleted, other, older])

        XCTAssertEqual(items.map(\.uniqueIdentifier), [sharedID.uuidString, other.id.uuidString])
        XCTAssertEqual(items.first?.attributeSet.title, "Older copy")
    }

    func testItemUsesUUIDIdentifierAndBookmarkDomain() throws {
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let bookmark = link("article/one", createdAt: .now)
        bookmark.title = "An Article"
        bookmark.domain = "example.com"
        bookmark.collection = reading
        try context.save()

        let item = try XCTUnwrap(SpotlightIndexer.items(for: [bookmark]).first)

        XCTAssertEqual(item.uniqueIdentifier, bookmark.id.uuidString)
        XCTAssertEqual(item.domainIdentifier, "bookmark")
        XCTAssertEqual(item.attributeSet.title, "An Article")
        XCTAssertEqual(item.attributeSet.contentDescription, "example.com")
        let keywords = item.attributeSet.keywords ?? []
        XCTAssertTrue(keywords.contains("example.com"))
        XCTAssertTrue(keywords.contains("/article/one"))
        XCTAssertTrue(keywords.contains("Reading"))
    }

    func testSnippetDescriptionIsTruncatedTo200() throws {
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.title = "Long"
        snippet.snippetBody = String(repeating: "a", count: 500)
        context.insert(snippet)
        try context.save()

        let item = try XCTUnwrap(SpotlightIndexer.items(for: [snippet]).first)

        XCTAssertEqual(item.attributeSet.contentDescription?.count, 200)
    }

    func testSpotlightItemCarriesRecognizedText() throws {
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        image.title = "Flight"
        image.recognizedText = "boarding pass"
        context.insert(image)

        let emptyImage = Bookmark(urlString: "", normalizedURLString: "")
        emptyImage.kind = .image
        emptyImage.title = "Blank"
        emptyImage.recognizedText = ""
        context.insert(emptyImage)
        try context.save()

        let items = SpotlightIndexer.items(for: [image, emptyImage])
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.uniqueIdentifier, $0) })

        XCTAssertEqual(byID[image.id.uuidString]?.attributeSet.textContent, "boarding pass")
        XCTAssertNil(byID[emptyImage.id.uuidString]?.attributeSet.textContent)
    }

    func testNoThumbnailWithoutStoredImageData() throws {
        let plain = link("plain", createdAt: .now)
        let withPreview = link("preview", createdAt: .now)
        withPreview.previewImageData = Self.pngData()
        try context.save()

        let items = SpotlightIndexer.items(for: [plain, withPreview])
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.uniqueIdentifier, $0) })

        XCTAssertNil(byID[plain.id.uuidString]?.attributeSet.thumbnailData)
        XCTAssertNotNil(byID[withPreview.id.uuidString]?.attributeSet.thumbnailData)
    }

    func testStaleIdentifiersAreOnlyThoseNoLongerIndexed() {
        let stale = SpotlightIndexer.staleIdentifiers(previous: ["a", "b", "c"], current: ["b", "c", "d"])
        XCTAssertEqual(stale, ["a"])
        XCTAssertTrue(SpotlightIndexer.staleIdentifiers(previous: [], current: ["a"]).isEmpty)
    }

    func testRecordsAreSendableSnapshotsWithCollectionCounts() throws {
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let first = link("one", createdAt: Date(timeIntervalSince1970: 1))
        first.collection = reading
        let second = link("two", createdAt: Date(timeIntervalSince1970: 2))
        second.collection = reading
        second.previewImageData = Self.pngData()
        try context.save()

        let records = SpotlightIndexer.records(for: [first, second])

        XCTAssertEqual(records.map(\.id), [first.id, second.id])
        XCTAssertEqual(records.map { $0.entity.collection?.itemCount }, [2, 2])
        // Image bytes stay out of the snapshot; the background pass loads them.
        XCTAssertEqual(records.map(\.modelID), [first.persistentModelID, second.persistentModelID])
    }

    func testBackgroundImageLoadReadsStoredData() async throws {
        let plain = link("plain", createdAt: Date(timeIntervalSince1970: 1))
        let withPreview = link("preview", createdAt: Date(timeIntervalSince1970: 2))
        withPreview.previewImageData = Self.pngData()
        try context.save()
        let ids = SpotlightIndexer.records(for: [plain, withPreview]).map(\.modelID)
        let container = try XCTUnwrap(container)

        let loaded = await Task.detached {
            let background = ModelContext(container)
            return ids.map { SpotlightIndexer.storedImageData(for: $0, in: background) != nil }
        }.value

        XCTAssertEqual(loaded, [false, true])
    }

    // MARK: - Fixtures

    private func link(_ slug: String, id: UUID = UUID(), createdAt: Date) -> Bookmark {
        let bookmark = Bookmark(
            id: id,
            urlString: "https://example.com/\(slug)",
            normalizedURLString: "https://example.com/\(slug)",
            createdAt: createdAt
        )
        bookmark.domain = "example.com"
        context.insert(bookmark)
        return bookmark
    }

    /// A 4x4 opaque PNG.
    private static func pngData() -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmap = CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        bitmap.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        bitmap.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        let output = NSMutableData()
        let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, bitmap.makeImage()!, nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }
}
