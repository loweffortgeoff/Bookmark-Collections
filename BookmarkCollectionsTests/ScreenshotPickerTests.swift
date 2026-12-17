import PhotosUI
import XCTest
@testable import BookmarkCollections

@MainActor
final class ScreenshotPickerTests: XCTestCase {
    func testPickerModesMapToPhotosFilters() {
        XCTAssertEqual(ImageLibraryPicker.photos.filter, .images)
        XCTAssertEqual(ImageLibraryPicker.screenshots.filter, .screenshots)
        XCTAssertNotEqual(ImageLibraryPicker.photos.filter, ImageLibraryPicker.screenshots.filter)
    }

    /// A picker counts as blocking, so a request that arrives while either
    /// picker is up is dropped and does not fire after it closes.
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
}
