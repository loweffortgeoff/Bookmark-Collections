import XCTest
@testable import BookmarkCollections

@MainActor
final class BookmarkInfoHeadingTests: XCTestCase {
    func testPresentationPreservesSavedTitleAndFurtherColons() {
        let link = Bookmark(urlString: "https://github.com/Owner/Project/", normalizedURLString: "")
        link.title = "owner/project: A tool: for notes"
        let heading = BookmarkInfoHeading(link)
        XCTAssertEqual(heading.title, "owner/project")
        XCTAssertEqual(heading.summary, "A tool: for notes")
        XCTAssertEqual(link.title, "owner/project: A tool: for notes")
    }

    func testUnrelatedTitlesStayWhole() {
        for url in ["https://example.org/a/b", "https://github.com/x/y", "https://github.com/a/b/issues"] {
            let link = Bookmark(urlString: url, normalizedURLString: "")
            link.title = "a/b: My own title"
            XCTAssertEqual(BookmarkInfoHeading(link).title, link.title)
            XCTAssertNil(BookmarkInfoHeading(link).summary)
        }
    }
}
