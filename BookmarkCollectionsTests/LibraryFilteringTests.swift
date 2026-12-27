import Foundation
import XCTest
@testable import BookmarkCollections

final class LibraryFilteringTests: XCTestCase {
    func testQuickFiltersCombineWithSearchSortAndFavoriteChanges() {
        let link = makeBookmark(path: "link", favorite: true)
        let image = makeBookmark(path: "image")
        image.kind = .image
        let snippet = makeBookmark(path: "snippet", favorite: true)
        snippet.kind = .text
        let deleted = makeBookmark(path: "deleted", favorite: true, deletedAt: Date())
        let library = [snippet, deleted, link, image]
        for row in library { row.title = "Maine " + row.kindRawValue }
        func results(_ scope: LibraryDestination, query: String = "MAINE") -> [UUID] {
            library.filter { scope.matches($0, searchText: query) }
                .sorted(using: BookmarkSort.title.descriptors(ascending: true)).map(\.id)
        }
        XCTAssertEqual(LibraryDestination.quickFilters, [.allItems, .links, .images, .snippets, .favorites])
        XCTAssertEqual(results(.allItems), [image.id, link.id, snippet.id])
        XCTAssertEqual(results(.favorites), [link.id, snippet.id])
        XCTAssertTrue(results(.images, query: "Maine link").isEmpty)
        XCTAssertEqual(results(.allItems, query: "Maine link"), [link.id])
        image.isFavorite = true
        XCTAssertEqual(results(.favorites), results(.allItems))
    }

    func testGridDensitiesFitDuringResizeAndRespectAccessibility() {
        for width in stride(from: CGFloat(320), through: 1440, by: 7) {
            let available = width - 2 * GridLayout.padding
            var previous = Int.max
            for density in LibraryDensity.allCases {
                let layout = GridLayout(width: width, isAccessibilitySize: false, density: density)
                let count = layout.columns.count
                XCTAssertLessThanOrEqual(count, previous)
                previous = count
                XCTAssertLessThanOrEqual(CGFloat(count) * layout.cellWidth + CGFloat(count - 1) * GridLayout.spacing, available)
                XCTAssertLessThanOrEqual(layout.cellWidth, density.widths.upperBound)
                let accessible = GridLayout(width: width, isAccessibilitySize: true, density: density)
                XCTAssertEqual(accessible.columns.count, 1)
                XCTAssertEqual(accessible.cellWidth, available)
            }
        }
    }

    func testDomainPaletteIsStableAcrossCaseAndLaunches() {
        XCTAssertEqual(TuckedTheme.Surface.link("VISITMAINE.COM"), .irisPool)
        XCTAssertEqual(TuckedTheme.Surface.link("nps.gov"), .reefLight)
        XCTAssertEqual(TuckedTheme.Surface.link("alltrails.com"), .indigoHour)
    }

    func testDestinationsIncludeOnlyTheirBookmarks() {
        let collection = BookmarkCollection(name: "Development", sortPosition: 0)
        let active = makeBookmark(path: "active")
        let favorite = makeBookmark(path: "favorite", favorite: true)
        let filed = makeBookmark(path: "filed", collection: collection)
        let deleted = makeBookmark(path: "deleted", deletedAt: Date())

        XCTAssertTrue(LibraryDestination.allItems.includes(active))
        XCTAssertTrue(LibraryDestination.allItems.includes(favorite))
        XCTAssertFalse(LibraryDestination.allItems.includes(deleted))
        XCTAssertTrue(LibraryDestination.favorites.includes(favorite))
        XCTAssertFalse(LibraryDestination.favorites.includes(active))
        XCTAssertTrue(LibraryDestination.collection(collection.id).includes(filed))
        XCTAssertFalse(LibraryDestination.collection(collection.id).includes(active))
        XCTAssertTrue(LibraryDestination.recentlyDeleted.includes(deleted))
        XCTAssertFalse(LibraryDestination.recentlyDeleted.includes(active))
    }

    func testSearchMatchesEverySupportedFieldCaseInsensitively() {
        let collection = BookmarkCollection(name: "Reference Material", sortPosition: 0)
        let bookmark = Bookmark(
            urlString: "https://example.com/path/to/SwiftData",
            normalizedURLString: "https://example.com/path/to/SwiftData"
        )
        bookmark.title = "Persistence Guide"
        bookmark.domain = "EXAMPLE.com"
        bookmark.collection = collection

        XCTAssertEqual(LibraryDestination.searchQuery("  persistence \n"), "persistence")
        XCTAssertTrue(LibraryDestination.allItems.matches(bookmark, searchText: "persistence"))
        XCTAssertTrue(LibraryDestination.allItems.matches(bookmark, searchText: "example.COM"))
        XCTAssertTrue(LibraryDestination.allItems.matches(bookmark, searchText: "swiftdata"))
        XCTAssertTrue(LibraryDestination.allItems.matches(bookmark, searchText: "reference"))
        XCTAssertTrue(LibraryDestination.allItems.matches(bookmark, searchText: "  "))
        XCTAssertFalse(LibraryDestination.allItems.matches(bookmark, searchText: "photography"))
    }

    func testEverySortUsesUUIDAsAStableTieBreaker() {
        let firstID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let secondID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let first = makeBookmark(path: "same", id: firstID)
        let second = makeBookmark(path: "same", id: secondID)
        let date = Date(timeIntervalSince1970: 100)
        for bookmark in [first, second] {
            bookmark.title = "Same"
            bookmark.domain = "example.com"
            bookmark.createdAt = date
            bookmark.modifiedAt = date
        }

        for sort in BookmarkSort.allCases {
            let ordered = [second, first].sorted(using: sort.descriptors(ascending: true))
            XCTAssertEqual(ordered.map(\.id), [firstID, secondID], String(describing: sort))
        }
    }

    func testEverySortPutsEqualIDClonesOldestFirst() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let older = makeBookmark(path: "same", id: id)
        let newer = makeBookmark(path: "same", id: id)
        for bookmark in [older, newer] {
            bookmark.title = "Same"
            bookmark.domain = "example.com"
            bookmark.modifiedAt = Date(timeIntervalSince1970: 100)
        }
        older.createdAt = Date(timeIntervalSince1970: 100)
        newer.createdAt = Date(timeIntervalSince1970: 200)

        for sort in BookmarkSort.allCases {
            for input in [[older, newer], [newer, older]] {
                let ordered = input.sorted(using: sort.descriptors(ascending: true))
                XCTAssertEqual(ordered.map(\.createdAt), [older.createdAt, newer.createdAt], String(describing: sort))
            }
        }
    }

    func testLastOpenedSortPutsRecentFirstAndNeverOpenedLast() {
        let never = makeBookmark(path: "never")
        let old = makeBookmark(path: "old")
        old.lastOpenedAt = Date(timeIntervalSince1970: 100)
        let recent = makeBookmark(path: "recent")
        recent.lastOpenedAt = Date(timeIntervalSince1970: 200)

        let ordered = [old, never, recent].sorted(using: BookmarkSort.lastOpened.descriptors(ascending: false))
        XCTAssertEqual(ordered.map(\.id), [recent.id, old.id, never.id])
    }

    func testImagesDestinationIncludesOnlyImageKind() {
        let link = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        let deletedImage = Bookmark(urlString: "", normalizedURLString: "")
        deletedImage.kind = .image
        deletedImage.deletedAt = Date()

        XCTAssertTrue(LibraryDestination.images.includes(image))
        XCTAssertFalse(LibraryDestination.images.includes(link))
        XCTAssertFalse(LibraryDestination.images.includes(deletedImage))
    }

    func testLinksDestinationExcludesImageKind() {
        let link = Bookmark(urlString: "https://example.com/a", normalizedURLString: "https://example.com/a")
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image

        XCTAssertTrue(LibraryDestination.links.includes(link))
        XCTAssertFalse(LibraryDestination.links.includes(image))
    }

    func testDestinationCountsMatchInclusionRules() {
        let development = BookmarkCollection(name: "Development", sortPosition: 0)
        let research = BookmarkCollection(name: "Research", sortPosition: 1)

        let activeLink = makeBookmark(path: "active-link")
        let favoriteLink = makeBookmark(path: "favorite-link", favorite: true)
        let filedLink = makeBookmark(path: "filed-link", collection: development)
        let image = makeBookmark(path: "image")
        image.kind = .image
        let favoriteImage = makeBookmark(path: "favorite-image", favorite: true, collection: research)
        favoriteImage.kind = .image
        let deletedLink = makeBookmark(path: "deleted-link", deletedAt: Date())
        let deletedInCollection = makeBookmark(path: "deleted-filed", collection: development, deletedAt: Date())

        let bookmarks = [
            activeLink, favoriteLink, filedLink, image, favoriteImage, deletedLink, deletedInCollection
        ]

        XCTAssertEqual(LibraryDestination.allItems.count(in: bookmarks), 5)
        XCTAssertEqual(LibraryDestination.links.count(in: bookmarks), 3)
        XCTAssertEqual(LibraryDestination.images.count(in: bookmarks), 2)
        XCTAssertEqual(LibraryDestination.favorites.count(in: bookmarks), 2)
        XCTAssertEqual(LibraryDestination.collection(development.id).count(in: bookmarks), 1)
        XCTAssertEqual(LibraryDestination.collection(research.id).count(in: bookmarks), 1)
        XCTAssertEqual(LibraryDestination.collection(UUID()).count(in: bookmarks), 0)
        XCTAssertEqual(LibraryDestination.recentlyDeleted.count(in: bookmarks), 2)
        XCTAssertEqual(LibraryDestination.allItems.count(in: []), 0)
    }

    func testOnePassCountsMatchEachDestinationsOwnCount() {
        let development = BookmarkCollection(name: "Development", sortPosition: 0)
        let link = makeBookmark(path: "link", favorite: true, collection: development)
        let image = makeBookmark(path: "image")
        image.kind = .image
        let snippet = makeBookmark(path: "snippet", collection: development)
        snippet.kind = .text
        let forgotten = makeBookmark(path: "forgotten")
        forgotten.createdAt = Date().addingTimeInterval(-(UntuckRules.forgottenAge + 60))
        let deleted = makeBookmark(path: "deleted", favorite: true, collection: development, deletedAt: Date())
        let bookmarks = [link, image, snippet, forgotten, deleted]

        let counts = LibraryDestination.counts(in: bookmarks)
        XCTAssertEqual(counts[.forgotten], 1)
        let destinations: [LibraryDestination] = [
            .allItems, .favorites, .links, .images, .snippets,
            .collection(development.id), .collection(UUID()), .forgotten, .recentlyDeleted
        ]
        for destination in destinations {
            XCTAssertEqual(
                counts[destination, default: 0],
                destination.count(in: bookmarks),
                String(describing: destination)
            )
        }
    }

    func testForgottenDestinationMembership() {
        let ancient = makeBookmark(path: "ancient")
        ancient.createdAt = Date().addingTimeInterval(-(UntuckRules.forgottenAge + 60))
        let opened = makeBookmark(path: "opened")
        opened.createdAt = Date().addingTimeInterval(-(UntuckRules.forgottenAge + 60))
        opened.lastOpenedAt = Date()
        let young = makeBookmark(path: "young")

        XCTAssertTrue(LibraryDestination.forgotten.includes(ancient))
        XCTAssertFalse(LibraryDestination.forgotten.includes(opened))
        XCTAssertFalse(LibraryDestination.forgotten.includes(young))
    }

    func testSnippetsDestinationIncludesOnlyTextBookmarks() {
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.snippetBody = "A saved paragraph"
        snippet.title = "A saved paragraph"

        let link = Bookmark(
            urlString: "https://example.com/story",
            normalizedURLString: "https://example.com/story"
        )

        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image

        XCTAssertTrue(LibraryDestination.snippets.includes(snippet))
        XCTAssertFalse(LibraryDestination.snippets.includes(link))
        XCTAssertFalse(LibraryDestination.snippets.includes(image))

        XCTAssertFalse(LibraryDestination.links.includes(snippet))
        XCTAssertFalse(LibraryDestination.images.includes(snippet))
        XCTAssertTrue(LibraryDestination.allItems.includes(snippet))
    }

    func testSnippetsDestinationExcludesDeletedSnippets() {
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.snippetBody = "Deleted text"
        snippet.deletedAt = Date()

        XCTAssertFalse(LibraryDestination.snippets.includes(snippet))
        XCTAssertTrue(LibraryDestination.recentlyDeleted.includes(snippet))
    }

    func testSearchMatchesTextFoundOnlyInASnippetBody() {
        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.title = "Untitled note"
        snippet.snippetBody = "The migration runs on a Tuesday"

        XCTAssertTrue(
            LibraryDestination.allItems.matches(snippet, searchText: "tuesday")
        )
        XCTAssertFalse(
            LibraryDestination.allItems.matches(snippet, searchText: "wednesday")
        )
    }

    func testSearchMatchesRecognizedText() {
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        image.title = "Image — Dec 11, 2026 at 10:00 AM"
        image.recognizedText = "boarding pass gate 12"

        XCTAssertTrue(
            LibraryDestination.allItems.matches(image, searchText: "gate 12")
        )
        XCTAssertTrue(
            LibraryDestination.images.matches(image, searchText: "BOARDING")
        )
        XCTAssertFalse(
            LibraryDestination.allItems.matches(image, searchText: "baggage claim")
        )
    }

    func testSnippetsDestinationIdentifierAndTitle() {
        XCTAssertEqual(LibraryDestination.snippets.title, "Snippets")
        XCTAssertEqual(LibraryDestination.snippets.accessibilityIdentifier, "library.snippets")
        XCTAssertEqual(LibraryDestination.snippets.systemImage, "text.quote")
    }

    private func makeBookmark(
        path: String,
        id: UUID = UUID(),
        favorite: Bool = false,
        collection: BookmarkCollection? = nil,
        deletedAt: Date? = nil
    ) -> Bookmark {
        let bookmark = Bookmark(
            id: id,
            urlString: "https://example.com/\(path)",
            normalizedURLString: "https://example.com/\(path)"
        )
        bookmark.isFavorite = favorite
        bookmark.collection = collection
        bookmark.deletedAt = deletedAt
        return bookmark
    }
}

