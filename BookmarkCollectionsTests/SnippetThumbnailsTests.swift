import ImageIO
import SwiftUI
import XCTest
@testable import BookmarkCollections

@MainActor
final class SnippetThumbnailsTests: XCTestCase {
    private func pngData(size: Int) throws -> Data {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.9, green: 0.4, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    private func pixelSize(of data: Data) throws -> Int {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return max(image.width, image.height)
    }

    private func bookmark(image: Data?) -> Bookmark {
        let bookmark = Bookmark(urlString: "", normalizedURLString: "")
        bookmark.kind = .image
        bookmark.previewImageData = image
        return bookmark
    }

    func testThumbnailIsDownsampled() throws {
        let row = bookmark(image: try pngData(size: 1200))
        let thumbnail = try XCTUnwrap(SnippetThumbnails.make(for: [row])[row.id])
        XCTAssertLessThanOrEqual(try pixelSize(of: thumbnail), SnippetThumbnails.maximumPixelSize)
    }

    func testRowsWithoutImageDataOrWithBadDataGetNoThumbnail() throws {
        let empty = bookmark(image: nil)
        let broken = bookmark(image: Data("not an image".utf8))
        XCTAssertTrue(SnippetThumbnails.make(for: [empty, broken]).isEmpty)
    }

    func testListOnlyDecodesTheVisibleRows() throws {
        let image = try pngData(size: 200)
        let rows = (0..<8).map { _ in bookmark(image: image) }
        let thumbnails = SnippetThumbnails.forList(rows)
        XCTAssertEqual(thumbnails.count, BookmarkListSnippet.visibleCount)
        XCTAssertEqual(Set(thumbnails.keys), Set(rows.prefix(BookmarkListSnippet.visibleCount).map(\.id)))
    }
}
