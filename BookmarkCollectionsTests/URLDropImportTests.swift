import ImageIO
import SwiftData
import UniformTypeIdentifiers
import XCTest
@testable import BookmarkCollections

@MainActor
final class URLDropImportTests: XCTestCase {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    private func withLockedStore(_ count: Int, _ action: (ModelContainer) throws -> Void) throws {
        let oldAccess = PurchaseAccess.isUnlocked
        let oldAvailability = PurchaseAccess.isProductAvailable
        PurchaseAccess.setUnlocked(false)
        PurchaseAccess.setProductAvailable(true)
        defer {
            PurchaseAccess.setUnlocked(oldAccess)
            PurchaseAccess.setProductAvailable(oldAvailability)
        }
        let container = try makeContainer()
        let repository = BookmarkRepository(context: container.mainContext, isUnlocked: true)
        for index in 0..<count { _ = try repository.save(url: "https://audit.example/\(index)") }
        try action(container)
    }

    private func url(_ string: String) -> URL {
        URL(string: string)!
    }

    private func bookmark(_ normalized: String, in context: ModelContext) throws -> Bookmark? {
        try context.fetch(FetchDescriptor<Bookmark>(predicate: #Predicate { $0.normalizedURLString == normalized })).first
    }

    func testDropIntoEmptyLibrarySavesValidLinks() throws {
        let container = try makeContainer()
        let summary = LibraryImportService(context: container.mainContext).importDroppedURLs(
            [url("https://example.com/a"), url("https://example.com/b")],
            collection: nil
        )

        XCTAssertEqual(summary.newCount, 2)
        XCTAssertTrue(summary.failedLines.isEmpty)
        XCTAssertFalse(summary.stoppedAtLimit)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Bookmark>()), 2)
    }

    func testDropInCollectionAssignsNewLinksAndPreservesExistingOrganization() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let collectionA = BookmarkCollection(name: "A", sortPosition: 0)
        let collectionB = BookmarkCollection(name: "B", sortPosition: 1)
        context.insert(collectionA)
        context.insert(collectionB)
        let repository = BookmarkRepository(context: context, isUnlocked: true)
        _ = try repository.save(url: "https://example.com/existing", collection: collectionA, favorite: true)

        let summary = LibraryImportService(context: context).importDroppedURLs(
            [url("https://example.com/existing"), url("https://example.com/new")],
            collection: collectionB
        )

        XCTAssertEqual(summary.newCount, 1)
        XCTAssertEqual(summary.duplicateCount, 1)
        let new = try XCTUnwrap(bookmark("https://example.com/new", in: context))
        XCTAssertEqual(new.collection?.name, "B")
        XCTAssertFalse(new.isFavorite)
        let existing = try XCTUnwrap(bookmark("https://example.com/existing", in: context))
        XCTAssertEqual(existing.collection?.name, "A")
        XCTAssertTrue(existing.isFavorite)
    }

    func testDropSkipsFileURLsSilentlyAndReportsNonFileInvalidURLsWithoutAborting() throws {
        let container = try makeContainer()
        let summary = LibraryImportService(context: container.mainContext).importDroppedURLs([
            // A dropped image file now saves as an image (spec §5.3); only
            // non-image files reach this path and are skipped.
            url("file:///tmp/notes.pdf"),
            url("mailto:test@example.com"),
            url("https://valid-1.example"),
            url("https://"),
            url("https://valid-2.example")
        ])

        XCTAssertEqual(summary.newCount, 2)
        XCTAssertEqual(summary.failedLines, ["mailto:test@example.com", "https://"])
        XCTAssertFalse(summary.stoppedAtLimit)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Bookmark>()), 2)
    }

    func testDropRestoresRecentlyDeletedLinkAndPreservesOrganization() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = BookmarkRepository(context: context, isUnlocked: true)
        guard case let .created(deleted) = try repository.save(url: "https://example.com/deleted", favorite: true) else {
            return XCTFail("Expected a new bookmark")
        }
        try repository.softDelete(deleted)

        let summary = LibraryImportService(context: context).importDroppedURLs([url("https://example.com/deleted")])

        XCTAssertEqual(summary.restoredCount, 1)
        XCTAssertNil(deleted.deletedAt)
        XCTAssertTrue(deleted.isFavorite)
    }

    func testDropStoppingAtFreeLimitKeepsSavedLinksAndFlagsStoppedAtLimit() throws {
        try withLockedStore(9) { container in
            let summary = LibraryImportService(context: container.mainContext).importDroppedURLs([
                url("https://audit.example/drop-a"),
                url("https://audit.example/drop-b"),
                url("https://audit.example/drop-c")
            ])

            XCTAssertEqual(summary.newCount, 1)
            XCTAssertTrue(summary.stoppedAtLimit)
            XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Bookmark>()), 10)
        }
    }

    /// Safari's address bar drags a promised `.webloc` file; SwiftUI delivers
    /// that file URL instead of the web URL.
    func testDropReadsLinkFromSafariWeblocFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let webloc = folder.appendingPathComponent("This Week in Tech.webloc")
        let data = try PropertyListSerialization.data(
            fromPropertyList: ["URL": "https://twit.tv/"], format: .binary, options: 0
        )
        try data.write(to: webloc)

        let container = try makeContainer()
        let context = container.mainContext
        let collection = BookmarkCollection(name: "Test", sortPosition: 0)
        context.insert(collection)

        let summary = LibraryImportService(context: context).importDroppedURLs([webloc], collection: collection)

        XCTAssertEqual(summary.newCount, 1)
        XCTAssertTrue(summary.failedLines.isEmpty)
        let saved = try XCTUnwrap(try context.fetch(FetchDescriptor<Bookmark>()).first)
        XCTAssertEqual(saved.urlString, "https://twit.tv/")
        XCTAssertEqual(saved.collection?.id, collection.id)
    }

    // MARK: - Drop classification (spec §5.3)

    func testDropPrefersURLOverImageInSameItem() async throws {
        let provider = NSItemProvider()
        let link = url("https://example.com/photo.png")
        provider.registerDataRepresentation(forTypeIdentifier: UTType.url.identifier, visibility: .all) { completion in
            completion(link.dataRepresentation, nil)
            return nil
        }
        let png = try Self.pngData()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { completion in
            completion(png, nil)
            return nil
        }

        let drop = await LibraryGridView.loadDrop([provider])

        XCTAssertEqual(drop.urls, [link])
        XCTAssertTrue(drop.images.isEmpty)
    }

    func testDropRoutesImageFileToImages() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("shot.png")
        try Self.pngData().write(to: file)

        let drop = await LibraryGridView.loadDrop([NSItemProvider(object: file as NSURL)])

        XCTAssertTrue(drop.urls.isEmpty)
        XCTAssertEqual(drop.images.count, 1)
        XCTAssertEqual(drop.images.first?.title, "shot")
        XCTAssertNotNil(drop.images.first?.data)
    }

    func testDropRoutesImageDataWithoutURLToImages() async throws {
        let png = try Self.pngData()
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { completion in
            completion(png, nil)
            return nil
        }

        let drop = await LibraryGridView.loadDrop([provider])

        XCTAssertTrue(drop.urls.isEmpty)
        XCTAssertEqual(drop.images.first?.data, png)
    }

    /// A Finder file drag on macOS 27.2 arrives as image data with no name;
    /// the file URLs ride on the drag pasteboard (Mac check, 2026-12-11).
    func testUntitledDroppedImagesTakeFileNamesFromDragPasteboard() {
        var drop = LibraryGridView.DropContents(
            urls: [URL(string: "https://example.org")!],
            images: [
                ImageImportItem(data: Data(), title: "kept", label: "kept.png"),
                ImageImportItem(data: Data(), title: nil, label: "Dropped image"),
                ImageImportItem(data: Data(), title: nil, label: "Dropped image"),
            ]
        )
        let files = ["/tmp/kept.png", "/tmp/link.webloc", "/tmp/Beach Day.png", "/tmp/notes.JPG"]
            .map { URL(fileURLWithPath: $0) }

        LibraryGridView.nameUntitledImages(&drop, fileURLs: files)

        XCTAssertEqual(drop.images.map(\.title), ["kept", "Beach Day", "notes"])
        XCTAssertEqual(drop.images.map(\.label), ["kept.png", "Beach Day.png", "notes.JPG"])
    }

    /// When the counts differ, a name cannot be matched to its picture.
    func testUntitledDroppedImagesKeepFallbackWhenFileCountDiffers() {
        var drop = LibraryGridView.DropContents(images: [
            ImageImportItem(data: Data(), title: nil, label: "Dropped image"),
        ])
        let files = ["/tmp/a.png", "/tmp/b.png"].map { URL(fileURLWithPath: $0) }

        LibraryGridView.nameUntitledImages(&drop, fileURLs: files)

        XCTAssertNil(drop.images.first?.title)
    }

    /// A non-image file is not an image. It stays on the link path, which
    /// reads a `.webloc` and skips any other file without a message.
    func testDropSkipsNonImageFileSilently() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let pdf = folder.appendingPathComponent("notes.pdf")
        try Data("%PDF-1.4".utf8).write(to: pdf)

        // A Finder PDF drag can also carry an image flavor (its preview).
        let provider = NSItemProvider(object: pdf as NSURL)
        let png = try Self.pngData()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { completion in
            completion(png, nil)
            return nil
        }

        let drop = await LibraryGridView.loadDrop([provider])
        XCTAssertTrue(drop.images.isEmpty)

        let container = try makeContainer()
        let summary = LibraryImportService(context: container.mainContext).importDroppedURLs(drop.urls)
        XCTAssertEqual(summary.newCount, 0)
        XCTAssertTrue(summary.failedLines.isEmpty)
    }

    func testDropKeepsSafariWeblocFileOnLinkPath() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let webloc = folder.appendingPathComponent("Page.webloc")
        let data = try PropertyListSerialization.data(
            fromPropertyList: ["URL": "https://twit.tv/"], format: .binary, options: 0
        )
        try data.write(to: webloc)

        let drop = await LibraryGridView.loadDrop([NSItemProvider(object: webloc as NSURL)])

        XCTAssertTrue(drop.images.isEmpty)
        XCTAssertEqual(drop.urls.map(\.lastPathComponent), ["Page.webloc"])
    }

    func testMixedDropAtFreeLimitKeepsSavedAndCountsImages() throws {
        let png = try Self.pngData()
        try withLockedStore(8) { container in
            let drop = LibraryGridView.DropContents(
                urls: [url("https://audit.example/mixed-a")],
                images: [
                    ImageImportItem(data: png, title: nil, label: "Dropped image"),
                    ImageImportItem(data: png, title: nil, label: "Dropped image")
                ]
            )

            let summary = LibraryGridView.importDrop(drop, into: nil, context: container.mainContext)

            XCTAssertEqual(summary.newCount, 2, "One link and one image fit under the limit.")
            XCTAssertTrue(summary.stoppedAtLimit)
            XCTAssertEqual(summary.imageCount, 2)
            XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Bookmark>()), 10)
        }
    }

    private func makeFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func pngData() throws -> Data {
        let context = try XCTUnwrap(
            CGContext(
                data: nil,
                width: 8,
                height: 8,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        )
        context.setFillColor(red: 0.4, green: 0.6, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
