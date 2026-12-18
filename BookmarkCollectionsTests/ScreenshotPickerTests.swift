import ImageIO
import PhotosUI
import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class ScreenshotPickerTests: XCTestCase {
    // MARK: - Mode mapping

    func testPickerModesMapToPhotosFilters() {
        XCTAssertEqual(ImageLibraryPicker.photos.filter, .images)
        XCTAssertEqual(ImageLibraryPicker.screenshots.filter, .screenshots)
        XCTAssertNotEqual(ImageLibraryPicker.photos.filter, ImageLibraryPicker.screenshots.filter)
    }

    // MARK: - Target selection and reset

    func testPresentationCapturesCollectionAndResetsAcrossDestinations() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let design = BookmarkCollection(name: "Design", sortPosition: 0)
        let receipts = BookmarkCollection(name: "Receipts", sortPosition: 1)
        context.insert(design)
        context.insert(receipts)
        try context.save()
        let collections = [design, receipts]

        var state = ImagePickerPresentation()
        XCTAssertFalse(state.isPresented)
        XCTAssertNil(state.targetCollection)

        // Present Screenshots inside a collection: captures that collection.
        state.present(.screenshots, destination: .collection(design.id), collections: collections)
        XCTAssertEqual(state.activePicker, .screenshots)
        XCTAssertTrue(state.isPresented)
        XCTAssertTrue(state.targetCollection === design)

        // Dismissing the other picker mode does not disturb the active one.
        state.dismiss(.photos)
        XCTAssertEqual(state.activePicker, .screenshots)

        // Dismissing Screenshots clears activePicker while preserving targetCollection
        // for the selection callback that SwiftUI can deliver right after dismissal.
        state.dismiss(.screenshots)
        XCTAssertFalse(state.isPresented)
        XCTAssertNil(state.activePicker)
        XCTAssertTrue(state.targetCollection === design)

        // Reopening Photos from non-collection destinations resets targetCollection to nil.
        let nonCollectionDestinations: [LibraryDestination?] = [
            nil, .allItems, .favorites, .links, .images, .snippets, .forgotten, .recentlyDeleted
        ]
        for destination in nonCollectionDestinations {
            state.present(.photos, destination: destination, collections: collections)
            XCTAssertEqual(state.activePicker, .photos)
            XCTAssertNil(state.targetCollection, "Expected nil target for \(String(describing: destination))")
            state.dismiss(.photos)
            XCTAssertFalse(state.isPresented)
        }

        // Unknown collection ID resolves to nil rather than keeping a stale target.
        state.present(.screenshots, destination: .collection(receipts.id), collections: collections)
        XCTAssertTrue(state.targetCollection === receipts)
        state.present(.screenshots, destination: .collection(UUID()), collections: collections)
        XCTAssertNil(state.targetCollection)
    }

    // MARK: - Request blocking

    /// A blocked router drops picker requests rather than replaying them later
    /// (live picker blocking is checked in `LibraryRootView.blocksIncomingRequests`).
    func testPickerRequestsAreDroppedWhenBlocked() {
        for request in [MenuBarRequest.addPhotos, .addScreenshots] {
            let router = MenuBarRouter()
            router.request(request)
            XCTAssertNil(router.consume(blocked: true))
            XCTAssertNil(router.consume(blocked: false))

            router.request(request)
            XCTAssertEqual(router.consume(blocked: false), request)
        }
    }

    // MARK: - Mixed async import outcomes and OCR readiness

    func testAsyncPhotoImportHandlesMixedOutcomesAndPreservesTargetAndOCRState() async throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let screenshots = BookmarkCollection(name: "Screenshots", sortPosition: 0)
        context.insert(screenshots)
        try context.save()

        let png = try Self.pngData(width: 24, height: 24)
        let inputs: [ImageImportItem] = [
            ImageImportItem(data: png, title: nil, label: "Photo 1"),
            ImageImportItem(data: nil, title: nil, label: "Photo 2"),
            ImageImportItem(data: Data("corrupt".utf8), title: nil, label: "Photo 3"),
            ImageImportItem(data: png, title: nil, label: "Photo 4")
        ]

        let summary = await ImageImportService(context: context).importItems(
            count: inputs.count,
            into: screenshots
        ) { index in
            inputs[index]
        }

        XCTAssertEqual(summary.newCount, 2)
        XCTAssertFalse(summary.stoppedAtLimit)
        XCTAssertEqual(summary.failedLines, ["Photo 2", "Photo 3"])

        let saved = try context.fetch(FetchDescriptor<Bookmark>())
        XCTAssertEqual(saved.count, 2)
        XCTAssertTrue(saved.allSatisfy { $0.kind == .image })
        XCTAssertTrue(saved.allSatisfy { $0.collection === screenshots })
        XCTAssertTrue(saved.allSatisfy { $0.recognizedText == nil }, "Newly saved images remain queued for OCR.")
        XCTAssertEqual(Set(saved.map(\.title)).count, 2, "Untitled batch items keep distinct titles.")
    }

    // MARK: - Limit boundaries

    func testAsyncPhotoImportStopsImmediatelyWhenAlreadyAtFreeLimit() async throws {
        let oldAccess = PurchaseAccess.isUnlocked
        let oldAvailability = PurchaseAccess.isProductAvailable
        PurchaseAccess.setUnlocked(false)
        PurchaseAccess.setProductAvailable(true)
        defer {
            PurchaseAccess.setUnlocked(oldAccess)
            PurchaseAccess.setProductAvailable(oldAvailability)
        }

        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let repository = BookmarkRepository(context: context, isUnlocked: true)
        for index in 0..<BookmarkLimit.freeBookmarkLimit {
            _ = try repository.save(url: "https://example.com/at-limit/\(index)")
        }

        let png = try Self.pngData(width: 20, height: 20)
        var loaded: [Int] = []
        let summary = await ImageImportService(context: context).importItems(count: 3, into: nil) { index in
            loaded.append(index)
            return ImageImportItem(data: png, title: nil, label: "Photo \(index + 1)")
        }

        XCTAssertEqual(summary.newCount, 0)
        XCTAssertTrue(summary.stoppedAtLimit)
        XCTAssertTrue(summary.failedLines.isEmpty)
        XCTAssertEqual(loaded, [0], "Stops after the first item hits the limit.")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Bookmark>()), BookmarkLimit.freeBookmarkLimit)
    }

    func testAsyncPhotoImportSavesUpToLimitAndAllowsAllWhenUnlocked() async throws {
        let oldAccess = PurchaseAccess.isUnlocked
        let oldAvailability = PurchaseAccess.isProductAvailable
        defer {
            PurchaseAccess.setUnlocked(oldAccess)
            PurchaseAccess.setProductAvailable(oldAvailability)
        }

        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let target = BookmarkCollection(name: "Captures", sortPosition: 0)
        context.insert(target)
        let repository = BookmarkRepository(context: context, isUnlocked: true)
        for index in 0..<(BookmarkLimit.freeBookmarkLimit - 2) {
            _ = try repository.save(url: "https://example.com/near-limit/\(index)")
        }

        let png = try Self.pngData(width: 20, height: 20)

        // Locked at 8/10 with 4 selected: saves 2 into target, stops on 3rd, never loads 4th.
        PurchaseAccess.setUnlocked(false)
        PurchaseAccess.setProductAvailable(true)
        var lockedLoaded: [Int] = []
        let lockedSummary = await ImageImportService(context: context).importItems(count: 4, into: target) { index in
            lockedLoaded.append(index)
            return ImageImportItem(data: png, title: nil, label: "Photo \(index + 1)")
        }

        XCTAssertEqual(lockedSummary.newCount, 2)
        XCTAssertTrue(lockedSummary.stoppedAtLimit)
        XCTAssertEqual(lockedLoaded, [0, 1, 2])
        let imagesAfterLocked = try context.fetch(FetchDescriptor<Bookmark>()).filter { $0.kind == .image }
        XCTAssertEqual(imagesAfterLocked.count, 2)
        XCTAssertTrue(imagesAfterLocked.allSatisfy { $0.collection === target })

        // Unlocked: saves all 3 remaining items cleanly.
        PurchaseAccess.setUnlocked(true)
        let unlockedSummary = await ImageImportService(context: context).importItems(count: 3, into: target) { index in
            ImageImportItem(data: png, title: nil, label: "Photo \(index + 1)")
        }
        XCTAssertEqual(unlockedSummary.newCount, 3)
        XCTAssertFalse(unlockedSummary.stoppedAtLimit)
        XCTAssertTrue(unlockedSummary.failedLines.isEmpty)
        let imagesAfterUnlocked = try context.fetch(FetchDescriptor<Bookmark>()).filter { $0.kind == .image }
        XCTAssertEqual(imagesAfterUnlocked.count, 5)
    }

    private static func pngData(width: Int, height: Int) throws -> Data {
        let context = try XCTUnwrap(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())

        let output = NSMutableData()
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
