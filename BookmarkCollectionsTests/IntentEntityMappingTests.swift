import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class IntentEntityMappingTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    func testEntityTitleFallsBackToDomainThenSnippetLine() throws {
        let titled = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        titled.title = "A Title"
        titled.domain = "example.com"
        let untitled = Bookmark(urlString: "https://example.com/b", normalizedURLString: "https://example.com/b")
        untitled.domain = "example.com"
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.snippetBody = "\n  First line here  \nSecond line"
        [titled, untitled, snippet].forEach(context.insert)
        try context.save()

        XCTAssertEqual(BookmarkAppEntity(titled).title, "A Title")
        XCTAssertEqual(BookmarkAppEntity(untitled).title, "example.com")
        XCTAssertEqual(BookmarkAppEntity(snippet).title, "First line here")
    }

    func testSnippetEntityHasBodyAndNoURL() throws {
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.title = "Quote"
        snippet.snippetBody = "Keep this text."
        let link = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        link.domain = "example.com"
        context.insert(snippet)
        context.insert(link)
        try context.save()

        let snippetEntity = BookmarkAppEntity(snippet)
        XCTAssertEqual(snippetEntity.snippetBody, "Keep this text.")
        XCTAssertNil(snippetEntity.url)
        XCTAssertEqual(snippetEntity.kind, .snippet)
        XCTAssertEqual(snippetEntity.id, snippet.id)

        let linkEntity = BookmarkAppEntity(link)
        XCTAssertNil(linkEntity.snippetBody)
        XCTAssertEqual(linkEntity.url, URL(string: "https://example.com/a"))
        XCTAssertEqual(linkEntity.kind, .link)
    }

    func testURLRepresentationIsTheBookmarkURL() async throws {
        let link = Bookmark(urlString: "https://example.com/a?b=1", normalizedURLString: "https://example.com/a?b=1")
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        context.insert(link)
        context.insert(image)
        try context.save()

        let linkURL = await BookmarkAppEntity(link).urlRepresentation
        XCTAssertEqual(linkURL, URL(string: "https://example.com/a?b=1"))
        let imageURL = await BookmarkAppEntity(image).urlRepresentation
        XCTAssertNil(imageURL)
    }

    func testKindEnumRoundTrips() {
        for kind in Bookmark.Kind.allCases {
            XCTAssertEqual(BookmarkKindAppEnum(kind).kind, kind)
        }
        XCTAssertEqual(BookmarkKindAppEnum(.text), .snippet)
        XCTAssertEqual(BookmarkKindAppEnum(.image), .image)
        XCTAssertEqual(BookmarkKindAppEnum(.link), .link)
        XCTAssertEqual(BookmarkKindAppEnum.allCases.map(\.rawValue), ["link", "image", "snippet"])
    }

    func testSortEnumMirrorsIntentSort() {
        XCTAssertEqual(BookmarkSortAppEnum.allCases.map(\.sort), IntentSort.allCases)
    }

    func testCollectionEntityCountsActiveOnly() throws {
        let collection = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(collection)
        let active = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        active.collection = collection
        let deleted = Bookmark(urlString: "https://example.com/b", normalizedURLString: "https://example.com/b")
        deleted.collection = collection
        deleted.deletedAt = Date()
        context.insert(active)
        context.insert(deleted)
        try context.save()

        let entity = CollectionAppEntity(collection)
        XCTAssertEqual(entity.id, collection.id)
        XCTAssertEqual(entity.name, "Reading")
        XCTAssertEqual(entity.itemCount, 1)

        active.title = "Filed"
        XCTAssertEqual(BookmarkAppEntity(active).collection?.id, collection.id)
    }
}
