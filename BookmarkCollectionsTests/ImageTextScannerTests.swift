import Foundation
import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class ImageTextScannerTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    func testScannerFillsTextWithoutChangingModifiedAt() async throws {
        let created = Date(timeIntervalSince1970: 1_000)
        let image = makeImage(title: "Receipt", createdAt: created, data: Data([1, 2, 3]))
        try context.save()

        let scanner = ImageTextScanner(context: context) { _ in "hello" }
        let count = try await scanner.scanPending(limit: 3)

        XCTAssertEqual(count, 1)
        XCTAssertEqual(image.recognizedText, "hello")
        XCTAssertEqual(image.modifiedAt, created)
    }

    func testScannerMarksUnreadableImageAsScannedEmpty() async throws {
        let image = makeImage(title: "Photo", createdAt: Date(timeIntervalSince1970: 1_000), data: Data([4, 5, 6]))
        try context.save()

        let scanner = ImageTextScanner(context: context) { _ in "" }
        let first = try await scanner.scanPending(limit: 3)
        let second = try await scanner.scanPending(limit: 3)

        XCTAssertEqual(first, 1)
        XCTAssertEqual(image.recognizedText, "")
        XCTAssertEqual(second, 0)
    }

    func testScannerSkipsLinksSnippetsAndDeleted() async throws {
        let link = Bookmark(
            urlString: "https://example.com/a",
            normalizedURLString: "https://example.com/a",
            createdAt: Date(timeIntervalSince1970: 100)
        )
        link.previewImageData = Data([1, 2, 3])
        context.insert(link)

        let snippet = Bookmark(
            urlString: "",
            normalizedURLString: "",
            createdAt: Date(timeIntervalSince1970: 200)
        )
        snippet.kind = .text
        snippet.snippetBody = "Some text"
        context.insert(snippet)

        let deletedImage = makeImage(
            title: "Deleted",
            createdAt: Date(timeIntervalSince1970: 300),
            data: Data([7, 8, 9])
        )
        deletedImage.deletedAt = Date()
        try context.save()

        let scanner = ImageTextScanner(context: context) { _ in "unexpected" }
        let count = try await scanner.scanPending(limit: 10)

        XCTAssertEqual(count, 0)
        XCTAssertNil(link.recognizedText)
        XCTAssertNil(snippet.recognizedText)
        XCTAssertNil(deletedImage.recognizedText)
    }

    func testScannerRespectsLimit() async throws {
        var images: [Bookmark] = []
        for index in 0..<5 {
            images.append(
                makeImage(
                    title: "Shot \(index)",
                    createdAt: Date(timeIntervalSince1970: Double(100 + index)),
                    data: Data([UInt8(index)])
                )
            )
        }
        try context.save()

        let scanner = ImageTextScanner(context: context) { data in
            "text-\(data.first ?? 255)"
        }
        let count = try await scanner.scanPending(limit: 2)

        XCTAssertEqual(count, 2)
        // Oldest two scanned first; remaining three stay nil.
        XCTAssertEqual(images[0].recognizedText, "text-0")
        XCTAssertEqual(images[1].recognizedText, "text-1")
        XCTAssertNil(images[2].recognizedText)
        XCTAssertNil(images[3].recognizedText)
        XCTAssertNil(images[4].recognizedText)
    }

    func testScannerMarksImageWithoutDataAsScannedEmpty() async throws {
        let image = makeImage(title: "Missing Bytes", createdAt: Date(timeIntervalSince1970: 100), data: nil)
        try context.save()

        let scanner = ImageTextScanner(context: context) { _ in "should not run" }
        let first = try await scanner.scanPending(limit: 3)
        let second = try await scanner.scanPending(limit: 3)

        XCTAssertEqual(first, 1)
        XCTAssertEqual(image.recognizedText, "")
        XCTAssertEqual(second, 0)
    }

    func testScannerMarksEmptyImageDataAsScannedEmpty() async throws {
        let image = makeImage(title: "Empty Bytes", createdAt: Date(timeIntervalSince1970: 100), data: Data())
        try context.save()

        let scanner = ImageTextScanner(context: context) { _ in "should not run" }
        let first = try await scanner.scanPending(limit: 3)
        let second = try await scanner.scanPending(limit: 3)

        XCTAssertEqual(first, 1)
        XCTAssertEqual(image.recognizedText, "")
        XCTAssertEqual(second, 0)
    }

    func testScanAllPendingDrainsMultipleBatches() async throws {
        var images: [Bookmark] = []
        for index in 0..<5 {
            images.append(
                makeImage(
                    title: "Batch \(index)",
                    createdAt: Date(timeIntervalSince1970: Double(100 + index)),
                    data: Data([UInt8(index)])
                )
            )
        }
        try context.save()

        let scanner = ImageTextScanner(context: context) { data in
            "scanned-\(data.first ?? 255)"
        }
        try await scanner.scanAllPending(batchLimit: 2)

        XCTAssertEqual(
            images.map(\.recognizedText),
            ["scanned-0", "scanned-1", "scanned-2", "scanned-3", "scanned-4"]
        )
    }

    func testScannerSkipsBookmarkSoftDeletedMidScan() async throws {
        let image = makeImage(title: "Deleted Mid-Scan", createdAt: Date(timeIntervalSince1970: 100), data: Data([9]))
        try context.save()

        let (startedStream, startedCont) = AsyncStream<Void>.makeStream()
        let (proceedStream, proceedCont) = AsyncStream<Void>.makeStream()
        let scanTask = Task { @MainActor in
            let scanner = ImageTextScanner(context: context) { _ in
                startedCont.yield()
                startedCont.finish()
                for await _ in proceedStream {}
                return "late text"
            }
            return try await scanner.scanPending(limit: 3)
        }
        for await _ in startedStream {}
        image.deletedAt = Date()
        try context.save()
        proceedCont.finish()

        let count = try await scanTask.value
        XCTAssertEqual(count, 0)
        XCTAssertNil(image.recognizedText)
    }

    func testScannerLeavesNilWhenCancelledDuringRecognition() async throws {
        let image = makeImage(title: "In Flight", createdAt: Date(timeIntervalSince1970: 100), data: Data([1]))
        try context.save()

        let started = expectation(description: "recognize started")
        let task = Task { @MainActor in
            let scanner = ImageTextScanner(context: context) { _ in
                started.fulfill()
                try? await Task.sleep(for: .seconds(5))
                return ""
            }
            _ = try? await scanner.scanPending(limit: 3)
        }
        await fulfillment(of: [started], timeout: 2)
        task.cancel()
        await task.value

        XCTAssertNil(image.recognizedText)
    }

    // MARK: - Fixtures

    @discardableResult
    private func makeImage(title: String, createdAt: Date, data: Data?) -> Bookmark {
        let bookmark = Bookmark(
            urlString: "",
            normalizedURLString: "",
            createdAt: createdAt
        )
        bookmark.kind = .image
        bookmark.title = title
        bookmark.metadataState = .ready
        bookmark.previewImageData = data
        context.insert(bookmark)
        return bookmark
    }
}
