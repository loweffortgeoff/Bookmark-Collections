import Foundation
import XCTest
@testable import BookmarkCollections

final class ImageTextRecognizerTests: XCTestCase {
    func testRecognizesFixtureText() async throws {
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "ocr-sample", withExtension: "png")
        )
        let data = try Data(contentsOf: url)

        let text = await ImageTextRecognizer.recognizeText(in: data)

        XCTAssertTrue(text.contains("Tucked OCR sample"), "Got: \(text)")
        XCTAssertTrue(text.contains("example.com"), "Got: \(text)")
    }

    func testReturnsEmptyStringForInvalidImageData() async {
        let text = await ImageTextRecognizer.recognizeText(in: Data("not an image".utf8))
        XCTAssertEqual(text, "")
    }

    func testReturnsEmptyStringForEmptyData() async {
        let text = await ImageTextRecognizer.recognizeText(in: Data())
        XCTAssertEqual(text, "")
    }

    func testWebLinksFindsHTTPOnly() {
        let links = ImageTextRecognizer.webLinks(
            in: "see https://a.com and mailto:x@y.z and http://b.org/p"
        )
        XCTAssertEqual(links, ["https://a.com", "http://b.org/p"])
    }

    func testWebLinksDeduplicatesInReadingOrder() {
        let links = ImageTextRecognizer.webLinks(
            in: "First https://example.com/one then https://example.com/two and https://example.com/one again."
        )
        XCTAssertEqual(links, ["https://example.com/one", "https://example.com/two"])
    }

    func testWebLinksUpgradesBareDomainToHTTPSAndDeduplicatesNormalized() {
        let links = ImageTextRecognizer.webLinks(
            in: "Visit example.com and HTTPS://EXAMPLE.COM/ then example.com/page and HTTPS://EXAMPLE.COM/page#top"
        )
        XCTAssertEqual(links, ["https://example.com", "https://example.com/page"])
    }

    func testWebLinksReturnsEmptyWhenNoLinksExist() {
        XCTAssertEqual(ImageTextRecognizer.webLinks(in: ""), [])
        XCTAssertEqual(ImageTextRecognizer.webLinks(in: "Just plain text with no web addresses."), [])
    }
}
