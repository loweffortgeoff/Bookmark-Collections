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

    /// The router drops a blocked picker request and does not replay it.
    /// That an open picker sets the block is view-private
    /// (`LibraryRootView.blocksIncomingRequests`), not covered here.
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
