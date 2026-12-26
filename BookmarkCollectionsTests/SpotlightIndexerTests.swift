import Synchronization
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
        defer { sync.stop() }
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

    private struct Entry: Equatable, Sendable {
        let title: String?
        let keywords: [String]
        let description: String?
        let text: String?
        let thumbnail: Data?

        init(_ item: CSSearchableItem) {
            let attributes = item.attributeSet
            title = attributes.title
            keywords = attributes.keywords ?? []
            description = attributes.contentDescription
            text = attributes.textContent
            thumbnail = attributes.thumbnailData
        }
    }

    private struct IndexLog {
        var entries: [String: Entry] = [:]
        var writes = 0
        var resets = 0
        var failAfterWrite = false
        var failDelete = false
    }

    private enum Failure: Error { case injected }

    private final class Probe: Sendable {
        let log = Mutex(IndexLog())
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        deinit { try? FileManager.default.removeItem(at: url) }

        var client: SpotlightIndexer.Client {
            .init(reset: { [self] in
                log.withLock { $0.resets += 1; $0.entries.removeAll() }
            }, index: { [self] items in
                try log.withLock { state in
                    state.writes += items.count
                    for item in items { state.entries[item.uniqueIdentifier] = Entry(item) }
                    if state.failAfterWrite { throw Failure.injected }
                }
            }, delete: { [self] ids in
                try log.withLock { state in
                    if state.failDelete { throw Failure.injected }
                    for id in ids { state.entries[id] = nil }
                }
            })
        }

        var writes: Int { log.withLock { $0.writes } }
        var entries: [String: Entry] { log.withLock { $0.entries } }
        var titles: [String: String] { entries.compactMapValues(\.title) }
    }

    private func sync(_ probe: Probe, force: Bool = false, now: Date = .now) async throws {
        try await SpotlightIndexer.reconcile(container: container, stateURL: probe.url,
                                              client: probe.client, now: now, force: force)
    }

    func testDeltaIncludesArtworkOCRAndAssociatedEntityWithoutTimestampChange() async throws {
        let p = Probe()
        let image = link("image", createdAt: .now)
        image.kind = .image
        let other = link("other", createdAt: .now)
        try context.save()
        try await sync(p)
        try await sync(p)
        XCTAssertEqual(p.writes, 2)
        image.previewImageData = Self.pngData()
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 3)
        image.recognizedText = "boarding"
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 4)
        other.lastOpenedAt = .now
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 5)
        other.isFavorite.toggle()
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 6)
        let clean = Probe()
        try await sync(clean)
        XCTAssertEqual(p.entries, clean.entries)
        XCTAssertNotNil(p.entries[image.id.uuidString]?.thumbnail)
        XCTAssertEqual(p.entries[image.id.uuidString]?.text, "boarding")
    }

    func testCollectionChangesExternalSaveAndCloneReplacementMatchRebuild() async throws {
        let p = Probe()
        let group = BookmarkCollection(name: "Trips", sortPosition: 0)
        context.insert(group)
        let first = link("first", createdAt: .distantPast)
        first.title = "First"
        first.collection = group
        let second = link("second", createdAt: .now)
        second.collection = group
        let clone = link("clone", id: first.id, createdAt: .now)
        clone.title = "Replacement"
        try context.save()
        try await sync(p)
        group.name = "Travel"
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 4)
        second.collection = nil
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 6)
        first.deletedAt = .now
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.titles[first.id.uuidString], "Replacement")
        first.deletedAt = nil
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.titles[first.id.uuidString], "First")
        let external = ModelContext(container)
        let shared = Bookmark(urlString: "", normalizedURLString: "")
        shared.kind = .text
        shared.title = "Shared"
        external.insert(shared)
        try external.save()
        try await sync(p)
        XCTAssertEqual(p.titles[shared.id.uuidString], "Shared")
        external.delete(shared)
        try external.save()
        try await sync(p)
        let clean = Probe()
        try await sync(clean)
        XCTAssertEqual(p.entries, clean.entries)
        XCTAssertEqual(p.titles.count, 2)
    }

    func testInterruptedUpgradePreservesLegacyResultsUntilUpsertSucceeds() async throws {
        let p = Probe()
        let kept = link("kept", createdAt: .now)
        kept.title = "Original"
        let removed = link("stale", createdAt: .now)
        try context.save()
        try await sync(p)
        let legacy = Array(p.entries.keys)
        let original = p.entries
        try FileManager.default.removeItem(at: p.url)
        kept.title = "Revised"
        removed.deletedAt = .now
        try context.save()
        let failing = SpotlightIndexer.Client(reset: p.client.reset, index: { _ in throw Failure.injected },
                                              delete: p.client.delete)
        do {
            try await SpotlightIndexer.reconcile(container: container, stateURL: p.url,
                                                  client: failing, legacyIDs: legacy)
            XCTFail("upgrade should fail")
        } catch Failure.injected {}
        XCTAssertEqual(p.entries, original)
        try await sync(p)
        XCTAssertEqual(p.titles, [kept.id.uuidString: "Revised"])
        XCTAssertEqual(p.log.withLock { $0.resets }, 1)
    }

    func testInterruptedWriteThenRevertAndDeleteRetries() async throws {
        let p = Probe()
        let row = link("one", createdAt: .now)
        row.title = "Before"
        try context.save()
        try await sync(p)
        row.title = "After"
        let added = link("two", createdAt: .now)
        try context.save()
        p.log.withLock { $0.failAfterWrite = true }
        do { try await sync(p); XCTFail("write should fail") } catch Failure.injected {}
        row.title = "Before"
        added.deletedAt = .now
        try context.save()
        p.log.withLock { $0.failAfterWrite = false; $0.failDelete = true }
        do { try await sync(p); XCTFail("deletion should fail") } catch Failure.injected {}
        p.log.withLock { $0.failDelete = false }
        try await sync(p)
        XCTAssertEqual(p.titles, [row.id.uuidString: "Before"])
        row.deletedAt = .now
        try context.save()
        try await sync(p)
        XCTAssertTrue(p.titles.isEmpty)
    }

    func testFetchFailurePreservesIndexAndRebuildRecovers() async throws {
        let p = Probe()
        _ = link("one", createdAt: .now)
        try context.save()
        let start = Date()
        try await sync(p, now: start)
        let prior = try Data(contentsOf: p.url)
        do {
            try await SpotlightIndexer.reconcile(container: container, stateURL: p.url,
                                                  client: p.client, fetch: { _ in throw Failure.injected })
            XCTFail("fetch should fail")
        } catch Failure.injected {}
        XCTAssertEqual(try Data(contentsOf: p.url), prior)
        XCTAssertEqual(p.titles.count, 1)
        try await sync(p, now: start.addingTimeInterval(7 * 86400))
        XCTAssertEqual(p.writes, 2)
        try await sync(p, force: true)
        XCTAssertEqual(p.writes, 3)
        try Data("invalid".utf8).write(to: p.url)
        try await sync(p)
        try FileManager.default.removeItem(at: p.url)
        try await sync(p)
        XCTAssertEqual(p.writes, 5)
        XCTAssertEqual(p.log.withLock { $0.resets }, 3)
    }

    func testShareAndJSONImportReachNextRefresh() async throws {
        let p = Probe()
        try await sync(p)
        let sharedContext = ModelContext(container)
        let repository = BookmarkRepository(context: sharedContext, isUnlocked: true)
        _ = try repository.saveSharedLink(
            url: "https://example.org/shared", collection: nil, favorite: false,
            preserveOrganization: true, suggestedTitle: "From Share", faviconData: nil,
            previewImageData: nil, metadataWasFetched: true
        )
        try await sync(p)
        XCTAssertEqual(Array(p.titles.values), ["From Share"])

        let source = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let snippet = try BookmarkRepository(context: source.mainContext, isUnlocked: true)
            .saveSnippet(title: "Imported", body: String(repeating: "a", count: 250))
        let backup = try await LibraryExportService(context: source.mainContext).exportJSON()
        _ = try LibraryImportService(context: context).importJSON(backup)
        try await sync(p)
        XCTAssertEqual(p.titles[snippet.id.uuidString], "Imported")
        let imported = try XCTUnwrap(context.fetch(FetchDescriptor<Bookmark>()).first { $0.kind == .text })
        imported.snippetBody += "beyond preview"
        try context.save()
        try await sync(p)
        XCTAssertEqual(p.writes, 3)
    }

    func testSaveDuringRefreshQueuesOnlyLatestSnapshot() async throws {
        let p = Probe()
        let row = link("one", createdAt: .now)
        row.title = "Before"
        try context.save()
        let (started, signal) = AsyncStream<Void>.makeStream()
        let (release, resume) = AsyncStream<Void>.makeStream()
        var runs = 0
        let scheduler = SpotlightSync(delay: .zero) {
            runs += 1
            do { try await self.sync(p) } catch { XCTFail(error.localizedDescription) }
            if runs == 1 {
                signal.yield()
                for await _ in release { break }
            }
        }
        scheduler.start()
        defer { scheduler.stop() }
        for await _ in started { break }
        row.title = "Intermediate"
        try context.save()
        row.title = "Latest"
        try context.save()
        resume.yield()
        await scheduler.waitUntilIdle()
        XCTAssertEqual(runs, 2)
        XCTAssertEqual(p.titles[row.id.uuidString], "Latest")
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
