import Foundation
import XCTest
@testable import BookmarkCollections

@MainActor
final class BookmarkRowTests: XCTestCase {
    func testDerivedTitleImageUsesFirstRecognizedTextLine() {
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        image.title = "Image — Dec 11, 2026 at 10:00 AM"
        image.recognizedText = "\n  Boarding Pass Gate 12  \nSeat 4A"

        XCTAssertEqual(BookmarkRow.subtitle(for: image, showsTrailingDate: false), "Boarding Pass Gate 12")
        XCTAssertEqual(BookmarkRow.subtitle(for: image, showsTrailingDate: true), "Boarding Pass Gate 12")
    }

    func testCustomTitleImageDoesNotUseRecognizedTextAsSubtitle() {
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        let image = Bookmark(urlString: "", normalizedURLString: "", createdAt: createdAt)
        image.kind = .image
        image.title = "Flight Confirmation"
        image.recognizedText = "Boarding Pass Gate 12"

        XCTAssertEqual(BookmarkRow.subtitle(for: image, showsTrailingDate: true), "Image")
        XCTAssertEqual(
            BookmarkRow.subtitle(for: image, showsTrailingDate: false),
            createdAt.formatted(date: .abbreviated, time: .omitted)
        )
    }

    func testDerivedTitleImageWithEmptyRecognizedTextFallsBack() {
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        let image = Bookmark(urlString: "", normalizedURLString: "", createdAt: createdAt)
        image.kind = .image
        image.title = "Image — Dec 11, 2026 at 10:00 AM"
        image.recognizedText = "   \n  "

        XCTAssertEqual(BookmarkRow.subtitle(for: image, showsTrailingDate: true), "Image")
        XCTAssertEqual(
            BookmarkRow.subtitle(for: image, showsTrailingDate: false),
            createdAt.formatted(date: .abbreviated, time: .omitted)
        )
    }

    func testLinkAndSnippetSubtitles() {
        let link = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        link.domain = "example.com"
        XCTAssertEqual(BookmarkRow.subtitle(for: link), "example.com")

        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        XCTAssertEqual(BookmarkRow.subtitle(for: snippet), "Snippet")
    }
}
