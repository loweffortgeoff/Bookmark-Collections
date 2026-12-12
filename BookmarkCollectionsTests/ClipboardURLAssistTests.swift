import ImageIO
import XCTest
@testable import BookmarkCollections

@MainActor
final class ClipboardURLAssistTests: XCTestCase {
    func testValidWebURLAcceptsHTTPAndHTTPSAndSchemelessDomains() {
        XCTAssertEqual(ClipboardURLAssist.validWebURL(from: "https://example.com/a"), "https://example.com/a")
        XCTAssertEqual(ClipboardURLAssist.validWebURL(from: "  http://example.com  "), "http://example.com")
        XCTAssertEqual(ClipboardURLAssist.validWebURL(from: "example.com/page"), "https://example.com/page")
    }

    func testValidWebURLRejectsProseContainingURLSnippetsEmailsAndNonWebSchemes() {
        let rejected: [String?] = [
            "Check out https://example.com today",
            "Just a note",
            "line 1\nline 2",
            "https://example.com/a\nhttps://example.com/b",
            "user@example.com",
            "mailto:a@b.com",
            "file:///tmp/x",
            "",
            "   ",
            nil
        ]
        for value in rejected {
            XCTAssertNil(ClipboardURLAssist.validWebURL(from: value), String(describing: value))
        }
    }

    func testClassifyPrefersLink() throws {
        let png = try Self.pngData()
        XCTAssertEqual(
            ClipboardURLAssist.classify(urlString: "https://a.com", imageData: png),
            .link("https://a.com")
        )
    }

    func testClassifyImageWhenNoLink() throws {
        let png = try Self.pngData()
        XCTAssertEqual(ClipboardURLAssist.classify(urlString: "hello", imageData: png), .image(png))
    }

    func testClassifyNoneForTextOnly() {
        XCTAssertEqual(ClipboardURLAssist.classify(urlString: "hello", imageData: nil), .none)
    }

    func testClassifyNoneForInvalidImageData() {
        XCTAssertEqual(
            ClipboardURLAssist.classify(urlString: nil, imageData: Data("not an image".utf8)),
            .none
        )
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
            CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    func testClipboardAssistSuppressedUnderUITesting() async {
        #if os(macOS)
        let url = await ClipboardURLAssist.currentClipboardURL(isUITesting: true)
        XCTAssertNil(url)
        #else
        let hasURL = await ClipboardURLAssist.clipboardHasProbableWebURL(isUITesting: true)
        XCTAssertFalse(hasURL)
        XCTAssertNil(ClipboardURLAssist.readClipboardURLForExplicitAction(isUITesting: true))
        #endif
    }

    func testMenuBarRouterConsumeDropsRequestWhenBlockedAndDeliversWhenUnblocked() {
        let router = MenuBarRouter()

        router.request(.saveFromClipboard)
        XCTAssertNil(router.consume(blocked: true))
        XCTAssertNil(router.consume(blocked: false), "A blocked request is dropped, not kept.")

        router.request(.saveFromClipboard)
        XCTAssertEqual(router.consume(blocked: false), .saveFromClipboard)
        XCTAssertNil(router.consume(blocked: false))
    }
}
