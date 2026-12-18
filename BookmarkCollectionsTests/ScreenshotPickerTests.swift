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
}
