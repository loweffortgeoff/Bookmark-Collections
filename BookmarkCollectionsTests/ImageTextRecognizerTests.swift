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
}
