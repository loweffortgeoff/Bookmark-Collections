import Foundation
import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class ImportExportTests: XCTestCase {
    func testTextImportReportsNewDuplicateRestoredAndInvalidLines() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: container.mainContext)
        _ = try repository.save(url: "https://example.com/existing")
        let deleted = try createdBookmark(from: repository.save(url: "https://example.com/deleted"))
        try repository.softDelete(deleted)
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importText("""

        https://example.com/new
        https://EXAMPLE.com/existing?utm_source=list
        https://example.com/deleted
        not a URL

        """)

        XCTAssertEqual(summary.newCount, 1)
        XCTAssertEqual(summary.duplicateCount, 1)
        XCTAssertEqual(summary.restoredCount, 1)
        XCTAssertEqual(summary.failedLines, ["not a URL"])
    }

    func testTextImportAcceptsBareDomainsAndRejectsOtherDottedText() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importText("""
        example.com
        www.example.org/page
        v1.2
        3.14
        user@example.com
        """)

        XCTAssertEqual(summary.newCount, 2)
        XCTAssertEqual(summary.failedLines, ["v1.2", "3.14", "user@example.com"])
        let saved = try container.mainContext.fetch(FetchDescriptor<Bookmark>()).map(\.normalizedURLString).sorted()
        XCTAssertEqual(saved, ["https://example.com/", "https://www.example.org/page"])
    }

    func testTextImportKeepsCollectionAndFavoriteOfExistingLink() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        container.mainContext.insert(reading)
        let repository = BookmarkRepository(context: container.mainContext)
        let saved = try createdBookmark(from: repository.save(
            url: "https://example.com/kept",
            collection: reading,
            favorite: true
        ))
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importText("https://example.com/kept")

        XCTAssertEqual(summary.duplicateCount, 1)
        XCTAssertEqual(saved.collection?.id, reading.id)
        XCTAssertTrue(saved.isFavorite)
    }

    func testRepeatSaveWithPreserveOrganizationKeepsCollectionAndFavorite() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        container.mainContext.insert(reading)
        let repository = BookmarkRepository(context: container.mainContext)
        let saved = try createdBookmark(from: repository.save(
            url: "https://example.com/kept",
            collection: reading,
            favorite: true
        ))

        _ = try repository.save(url: "https://example.com/kept", preserveOrganization: true)
        XCTAssertEqual(saved.collection?.id, reading.id)
        XCTAssertTrue(saved.isFavorite)

        // The Add Link form stays explicit: the default still overwrites.
        _ = try repository.save(url: "https://example.com/kept")
        XCTAssertNil(saved.collection)
        XCTAssertFalse(saved.isFavorite)
    }

    func testJSONRoundTripPreservesUserDataAndOrganization() async throws {
        let source = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let collectionID = UUID(uuidString: "00000000-0000-0000-0000-000000000010")!
        let bookmarkID = UUID(uuidString: "00000000-0000-0000-0000-000000000020")!
        let createdAt = Date(timeIntervalSince1970: 1_000)
        let modifiedAt = Date(timeIntervalSince1970: 2_000)
        let collection = BookmarkCollection(
            id: collectionID,
            name: "Research",
            sortPosition: 3,
            createdAt: createdAt,
            modifiedAt: modifiedAt
        )
        let bookmark = Bookmark(
            id: bookmarkID,
            urlString: "https://example.com/article?id=7",
            normalizedURLString: "https://example.com/article?id=7",
            createdAt: createdAt,
            modifiedAt: modifiedAt
        )
        bookmark.title = "My Edited Title"
        bookmark.domain = "example.com"
        bookmark.isFavorite = true
        bookmark.collection = collection
        bookmark.previewImageData = Data([9, 9, 9])
        bookmark.faviconData = Data([8, 8])
        source.mainContext.insert(collection)
        source.mainContext.insert(bookmark)
        try source.mainContext.save()
        let data = try await LibraryExportService(context: source.mainContext).exportJSON(
            exportedAt: Date(timeIntervalSince1970: 3_000)
        )

        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(json.contains("previewImageData"))
        XCTAssertFalse(json.contains("faviconData"))

        let destination = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: destination.mainContext).importJSON(data)

        let restoredCollection = try XCTUnwrap(
            destination.mainContext.fetch(FetchDescriptor<BookmarkCollection>()).first
        )
        let restoredBookmark = try XCTUnwrap(
            destination.mainContext.fetch(FetchDescriptor<Bookmark>()).first
        )
        XCTAssertEqual(restoredCollection.id, collectionID)
        XCTAssertEqual(restoredCollection.name, "Research")
        XCTAssertEqual(restoredCollection.sortPosition, 3)
        XCTAssertEqual(restoredCollection.createdAt, createdAt)
        XCTAssertEqual(restoredCollection.modifiedAt, modifiedAt)
        XCTAssertEqual(restoredBookmark.id, bookmarkID)
        XCTAssertEqual(restoredBookmark.urlString, "https://example.com/article?id=7")
        XCTAssertEqual(restoredBookmark.title, "My Edited Title")
        XCTAssertTrue(restoredBookmark.isFavorite)
        XCTAssertEqual(restoredBookmark.collection?.id, collectionID)
        XCTAssertEqual(restoredBookmark.createdAt, createdAt)
        XCTAssertEqual(restoredBookmark.modifiedAt, modifiedAt)
        XCTAssertEqual(restoredBookmark.metadataState, .pending)
        XCTAssertNil(restoredBookmark.previewImageData)
    }

    func testHTMLExportEscapesValuesAndDoesNotDuplicateFavorites() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let collection = BookmarkCollection(name: "Ideas & Notes", sortPosition: 0)
        let bookmark = Bookmark(
            urlString: "https://example.com/?a=1&b=\"two\"",
            normalizedURLString: "https://example.com/?a=1&b=%22two%22"
        )
        bookmark.title = "A <Useful> \"Link\""
        bookmark.domain = "example.com"
        bookmark.collection = collection
        bookmark.isFavorite = true
        container.mainContext.insert(collection)
        container.mainContext.insert(bookmark)
        try container.mainContext.save()

        let data = try LibraryExportService(context: container.mainContext).exportHTML()
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertTrue(html.contains("<!DOCTYPE NETSCAPE-Bookmark-file-1>"))
        XCTAssertTrue(html.contains("Ideas &amp; Notes"))
        XCTAssertTrue(html.contains("A &lt;Useful&gt; &quot;Link&quot;"))
        XCTAssertTrue(html.contains("HREF=\"https://example.com/?a=1&amp;b=&quot;two&quot;\""))
        XCTAssertTrue(html.contains("TAGS=\"favorite\""))
        XCTAssertEqual(html.components(separatedBy: "https://example.com/?a=1").count - 1, 1)
    }

    func testImageBookmarksAreInJSONButNotHTMLExport() async throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: container.mainContext)
        _ = try repository.save(url: "https://example.com/article")
        _ = try repository.saveImage(data: Data([1, 2, 3]), title: "Screenshot")

        let jsonData = try await LibraryExportService(context: container.mainContext).exportJSON(
            exportedAt: Date(timeIntervalSince1970: 3_000)
        )
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let document = try decoder.decode(BackupDocument.self, from: jsonData)
        XCTAssertEqual(document.version, 2)
        XCTAssertEqual(document.bookmarks.count, 1)
        XCTAssertEqual(document.bookmarks.first?.urlString, "https://example.com/article")
        XCTAssertEqual(document.images.map(\.title), ["Screenshot"])
        XCTAssertEqual(document.images.first?.imageData, Data([1, 2, 3]))

        let htmlData = try LibraryExportService(context: container.mainContext).exportHTML()
        let html = try XCTUnwrap(String(data: htmlData, encoding: .utf8))
        XCTAssertFalse(html.contains("Screenshot"))
        XCTAssertFalse(html.contains("HREF=\"\""))
    }

    func testJSONImportRejectsFutureVersions() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let data = Data("{\"version\":999,\"exportedAt\":\"1970-01-01T00:00:00Z\",\"collections\":[],\"bookmarks\":[]}".utf8)

        XCTAssertThrowsError(try LibraryImportService(context: container.mainContext).importJSON(data)) { error in
            XCTAssertEqual(error as? BackupDocument.Error, .unsupportedVersion(999))
        }
    }

    func testExportIncludesImagesAndRoundTrips() async throws {
        let source = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = source.mainContext
        let collection = BookmarkCollection(name: "Trips", sortPosition: 0)
        context.insert(collection)
        let bytes = try XCTUnwrap(Data(base64Encoded: Self.onePixelPNG))
        let image = Bookmark(urlString: "", normalizedURLString: "",
                             createdAt: Date(timeIntervalSince1970: 1_000),
                             modifiedAt: Date(timeIntervalSince1970: 2_000))
        image.kind = .image
        image.title = "Boarding pass"
        image.previewImageData = bytes
        image.recognizedText = "boarding pass gate 12"
        image.isFavorite = true
        image.collection = collection
        image.lastOpenedAt = Date(timeIntervalSince1970: 2_500)
        image.metadataState = .ready
        context.insert(image)
        let deletedImage = Bookmark(urlString: "", normalizedURLString: "",
                                    createdAt: Date(timeIntervalSince1970: 1_100))
        deletedImage.kind = .image
        deletedImage.title = "Old receipt"
        deletedImage.previewImageData = Data([7, 7])
        deletedImage.deletedAt = Date(timeIntervalSince1970: 3_000)
        context.insert(deletedImage)
        try context.save()

        let data = try await LibraryExportService(context: context).exportJSON()
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(json.contains("\"images\""))

        let destination = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let summary = try LibraryImportService(context: destination.mainContext).importJSON(data)
        XCTAssertEqual(summary.newCount, 2)
        XCTAssertEqual(summary.failedLines, [])

        let restored = try destination.mainContext.fetch(FetchDescriptor<Bookmark>())
        let restoredImage = try XCTUnwrap(restored.first { $0.id == image.id })
        XCTAssertEqual(restoredImage.kind, .image)
        XCTAssertEqual(restoredImage.previewImageData, bytes)
        XCTAssertNil(restoredImage.faviconData)
        XCTAssertEqual(restoredImage.title, "Boarding pass")
        XCTAssertEqual(restoredImage.collection?.name, "Trips")
        XCTAssertTrue(restoredImage.isFavorite)
        XCTAssertEqual(restoredImage.recognizedText, "boarding pass gate 12")
        XCTAssertEqual(restoredImage.createdAt, Date(timeIntervalSince1970: 1_000))
        XCTAssertEqual(restoredImage.modifiedAt, Date(timeIntervalSince1970: 2_000))
        XCTAssertEqual(restoredImage.lastOpenedAt, Date(timeIntervalSince1970: 2_500))
        XCTAssertNil(restoredImage.deletedAt)
        XCTAssertEqual(restoredImage.urlString, "")
        XCTAssertEqual(restoredImage.normalizedURLString, "")
        XCTAssertEqual(restoredImage.metadataState, .ready)

        let restoredDeleted = try XCTUnwrap(restored.first { $0.id == deletedImage.id })
        XCTAssertEqual(restoredDeleted.previewImageData, Data([7, 7]))
        XCTAssertEqual(restoredDeleted.deletedAt, Date(timeIntervalSince1970: 3_000))
        XCTAssertNil(restoredDeleted.recognizedText)
    }

    func testImportsVersion1FileUnchanged() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "glaze-export", withExtension: "json")
        )
        let data = try Data(contentsOf: url)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\"version\": 1"))

        let summary = try LibraryImportService(context: container.mainContext).importJSON(data)

        XCTAssertEqual(summary.newCount, 3)
        XCTAssertEqual(summary.duplicateCount, 0)
        XCTAssertEqual(summary.failedLines, [])
        let kinds = try container.mainContext.fetch(FetchDescriptor<Bookmark>()).map(\.kind)
        XCTAssertEqual(kinds.filter { $0 == .link }.count, 1)
        XCTAssertEqual(kinds.filter { $0 == .text }.count, 2)
        XCTAssertEqual(kinds.filter { $0 == .image }.count, 0)
    }

    func testReimportOfUnscannedBackupKeepsScannedText() async throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let image = try BookmarkRepository(context: context).saveImage(data: Data([1, 2, 3]), title: "Receipt")
        let data = try await LibraryExportService(context: context).exportJSON()
        image.recognizedText = "total 42"
        try context.save()

        let summary = try LibraryImportService(context: context).importJSON(data)

        XCTAssertEqual(summary.duplicateCount, 1)
        XCTAssertEqual(image.recognizedText, "total 42")
    }

    func testUnsupportedVersionHasReadableMessage() {
        let message = BackupDocument.Error.unsupportedVersion(3).localizedDescription
        XCTAssertTrue(message.contains("newer version of Tucked"))
    }

    func testRejectsVersion3File() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let data = Data("{\"version\":3,\"exportedAt\":\"1970-01-01T00:00:00Z\",\"collections\":[],\"bookmarks\":[],\"images\":[]}".utf8)

        XCTAssertThrowsError(try LibraryImportService(context: container.mainContext).importJSON(data)) { error in
            XCTAssertEqual(error as? BackupDocument.Error, .unsupportedVersion(3))
        }
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Bookmark>()), 0)
    }

    /// A 1×1 opaque PNG.
    private static let onePixelPNG =
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"

    func testJSONRoundTripPreservesLastOpenedAt() async throws {
        let source = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let openedAt = Date(timeIntervalSince1970: 2_500)
        let bookmark = Bookmark(
            urlString: "https://example.com/opened",
            normalizedURLString: "https://example.com/opened",
            createdAt: Date(timeIntervalSince1970: 1_000),
            modifiedAt: Date(timeIntervalSince1970: 2_000)
        )
        bookmark.lastOpenedAt = openedAt
        source.mainContext.insert(bookmark)
        try source.mainContext.save()

        let data = try await LibraryExportService(context: source.mainContext).exportJSON()
        let destination = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: destination.mainContext).importJSON(data)

        let restored = try XCTUnwrap(
            destination.mainContext.fetch(FetchDescriptor<Bookmark>()).first
        )
        XCTAssertEqual(restored.lastOpenedAt, openedAt)
    }

    func testJSONImportMissingLastOpenedAtDefaultsToNil() throws {
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-000000000020",
              "urlString": "https://example.com/article",
              "normalizedURLString": "https://example.com/article",
              "title": "Title",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01Z",
              "modifiedAt": "1970-01-01T00:00:02Z",
              "deletedAt": null
            }
          ]
        }
        """
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: container.mainContext)
            .importJSON(Data(json.utf8))
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<Bookmark>()).first
        )
        XCTAssertNil(restored.lastOpenedAt)
    }

    func testImportingAGlazeExportRestoresSnippetsAlongsideLinks() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "glaze-export", withExtension: "json")
        )
        let data = try Data(contentsOf: url)
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importJSON(data)

        XCTAssertEqual(summary.newCount, 3)
        let bookmarks = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
        let snippets = bookmarks.filter { $0.kind == .text }
        XCTAssertEqual(snippets.count, 2)

        let titled = try XCTUnwrap(snippets.first { $0.title == "A kept paragraph" })
        XCTAssertEqual(
            titled.snippetBody,
            "The part of the article worth keeping.\nAnd a second line."
        )
        XCTAssertEqual(titled.urlString, "https://example.com/article")
        XCTAssertEqual(titled.domain, "example.com")
        XCTAssertEqual(titled.normalizedURLString, "")
        XCTAssertTrue(titled.isFavorite)
        XCTAssertEqual(titled.collection?.name, "Reading")
        XCTAssertEqual(titled.metadataState, .ready)

        let derived = try XCTUnwrap(snippets.first { $0.title == "Derive my title from this line" })
        XCTAssertEqual(derived.urlString, "")
        XCTAssertEqual(derived.domain, "")
        XCTAssertNil(derived.collection)
    }

    func testImportingTheSameGlazeExportTwiceCreatesNoDuplicates() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "glaze-export", withExtension: "json")
        )
        let data = try Data(contentsOf: url)
        let service = LibraryImportService(context: container.mainContext)
        _ = try service.importJSON(data)

        let summary = try service.importJSON(data)

        XCTAssertEqual(summary.newCount, 0)
        let snippets = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
            .filter { $0.kind == .text }
        XCTAssertEqual(snippets.count, 2)
        XCTAssertEqual(summary.duplicateCount, 3)
    }

    func testJSONRoundTripPreservesSnippets() async throws {
        let source = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: source.mainContext)
        let collection = BookmarkCollection(name: "Research", sortPosition: 0)
        source.mainContext.insert(collection)
        let snippet = try repository.saveSnippet(
            title: "Kept",
            body: "Body text worth keeping",
            sourceURL: "https://example.com/source",
            collection: collection,
            favorite: true
        )
        let snippetID = snippet.id

        let data = try await LibraryExportService(context: source.mainContext).exportJSON()

        let destination = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        _ = try LibraryImportService(context: destination.mainContext).importJSON(data)

        let restored = try XCTUnwrap(
            try destination.mainContext.fetch(FetchDescriptor<Bookmark>())
                .first { $0.id == snippetID }
        )
        XCTAssertEqual(restored.kind, .text)
        XCTAssertEqual(restored.snippetBody, "Body text worth keeping")
        XCTAssertEqual(restored.title, "Kept")
        XCTAssertEqual(restored.urlString, "https://example.com/source")
        XCTAssertTrue(restored.isFavorite)
        XCTAssertEqual(restored.collection?.name, "Research")
    }

    func testJSONExportKeepsSnippetsOutOfTheBookmarksArray() async throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: container.mainContext)
        _ = try repository.save(url: "https://example.com/link")
        _ = try repository.saveSnippet(body: "Snippet text")

        let data = try await LibraryExportService(context: container.mainContext).exportJSON()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let document = try decoder.decode(BackupDocument.self, from: data)

        XCTAssertEqual(document.bookmarks.count, 1)
        XCTAssertEqual(document.bookmarks.first?.urlString, "https://example.com/link")
        XCTAssertEqual(document.snippets.count, 1)
        XCTAssertEqual(document.snippets.first?.body, "Snippet text")
    }

    func testHTMLExportOmitsSnippets() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let repository = BookmarkRepository(context: container.mainContext)
        _ = try repository.save(url: "https://example.com/link")
        _ = try repository.saveSnippet(body: "Snippet text that must not ship")

        let data = try LibraryExportService(context: container.mainContext).exportHTML()
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertTrue(html.contains("https://example.com/link"))
        XCTAssertFalse(html.contains("Snippet text that must not ship"))
    }

    func testHTMLExportUsesTuckedTitle() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let data = try LibraryExportService(context: container.mainContext).exportHTML()
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertTrue(html.contains("<TITLE>Tucked Bookmarks</TITLE>"))
        XCTAssertFalse(html.contains("Bookmark Collections"))
    }

    func testABackupWithoutASnippetsKeyStillImports() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let legacy = """
        {
          "version": 1,
          "exportedAt": "2026-08-01T09:00:00Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-0000000000D1",
              "urlString": "https://example.com/legacy",
              "normalizedURLString": "https://example.com/legacy",
              "title": "Legacy",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "2026-08-01T09:00:00Z",
              "modifiedAt": "2026-08-01T09:00:00Z",
              "deletedAt": null,
              "lastOpenedAt": null
            }
          ]
        }
        """
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importJSON(Data(legacy.utf8))

        XCTAssertEqual(summary.newCount, 1)
        XCTAssertEqual(
            try container.mainContext.fetch(FetchDescriptor<Bookmark>()).count,
            1
        )
    }

    func testImportRejectsABackupMissingBookmarksKey() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let truncated = """
        {
          "version": 1,
          "exportedAt": "2026-08-01T09:00:00Z",
          "collections": []
        }
        """
        let service = LibraryImportService(context: container.mainContext)

        XCTAssertThrowsError(try service.importJSON(Data(truncated.utf8))) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testImportingAnEqualDatedSnippetBackupRestoresIt() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "glaze-export", withExtension: "json")
        )
        let data = try Data(contentsOf: url)
        let service = LibraryImportService(context: container.mainContext)
        _ = try service.importJSON(data)

        let repository = BookmarkRepository(context: container.mainContext)
        let snippets = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
            .filter { $0.kind == .text }
        let toDelete = try XCTUnwrap(snippets.first { $0.title == "A kept paragraph" })
        // Older backups preserve newer deletions. Equal dates still apply the backup.
        try repository.softDelete(toDelete, at: toDelete.modifiedAt)

        let summary = try service.importJSON(data)

        XCTAssertEqual(summary.restoredCount, 1)
        let restored = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<Bookmark>())
                .first { $0.id == toDelete.id }
        )
        XCTAssertNil(restored.deletedAt)
    }

    func testImportedSnippetsArePersistedNotMerelyPending() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "glaze-export", withExtension: "json")
        )
        let data = try Data(contentsOf: url)
        let service = LibraryImportService(context: container.mainContext)

        _ = try service.importJSON(data)

        let otherContext = ModelContext(container)
        let snippets = try otherContext.fetch(FetchDescriptor<Bookmark>())
            .filter { $0.kind == .text }
        XCTAssertEqual(snippets.count, 2)
    }

    func testJSONImportAcceptsDatesWithFractionalSeconds() throws {
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03.000Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-0000000000E1",
              "urlString": "https://example.com/fractional",
              "normalizedURLString": "https://example.com/fractional",
              "title": "Fractional",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01.500Z",
              "modifiedAt": "1970-01-01T00:00:02.250Z",
              "deletedAt": null,
              "lastOpenedAt": "1970-01-01T00:00:02.750Z"
            }
          ]
        }
        """
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)

        let summary = try LibraryImportService(context: container.mainContext)
            .importJSON(Data(json.utf8))

        XCTAssertEqual(summary.newCount, 1)
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<Bookmark>()).first
        )
        XCTAssertEqual(restored.createdAt, Date(timeIntervalSince1970: 1.5))
        XCTAssertEqual(restored.modifiedAt, Date(timeIntervalSince1970: 2.25))
        XCTAssertEqual(restored.lastOpenedAt, Date(timeIntervalSince1970: 2.75))
    }

    func testJSONImportAcceptsDatesWithoutFractionalSeconds() throws {
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-0000000000E2",
              "urlString": "https://example.com/whole",
              "normalizedURLString": "https://example.com/whole",
              "title": "Whole",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01Z",
              "modifiedAt": "1970-01-01T00:00:02Z",
              "deletedAt": null,
              "lastOpenedAt": "1970-01-01T00:00:02Z"
            }
          ]
        }
        """
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)

        let summary = try LibraryImportService(context: container.mainContext)
            .importJSON(Data(json.utf8))

        XCTAssertEqual(summary.newCount, 1)
        let restored = try XCTUnwrap(
            container.mainContext.fetch(FetchDescriptor<Bookmark>()).first
        )
        XCTAssertEqual(restored.createdAt, Date(timeIntervalSince1970: 1))
        XCTAssertEqual(restored.modifiedAt, Date(timeIntervalSince1970: 2))
        XCTAssertEqual(restored.lastOpenedAt, Date(timeIntervalSince1970: 2))
    }

    func testASnippetSharingALinksIDIsReportedRatherThanApplied() throws {
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03.000Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-0000000000F1",
              "urlString": "https://example.com/keep-me",
              "normalizedURLString": "https://example.com/keep-me",
              "title": "Keep Me",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01.000Z",
              "modifiedAt": "1970-01-01T00:00:02.000Z",
              "deletedAt": null,
              "lastOpenedAt": null
            }
          ],
          "snippets": [
            {
              "id": "00000000-0000-0000-0000-0000000000F1",
              "title": "Collides",
              "body": "This snippet reuses the link's id.",
              "sourceUrl": null,
              "isFavorite": true,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01.000Z",
              "modifiedAt": "1970-01-01T00:00:02.000Z",
              "deletedAt": null,
              "lastOpenedAt": null
            }
          ]
        }
        """
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)

        let summary = try LibraryImportService(context: container.mainContext)
            .importJSON(Data(json.utf8))

        let bookmarks = try container.mainContext.fetch(FetchDescriptor<Bookmark>())
        XCTAssertEqual(bookmarks.count, 1)
        let link = try XCTUnwrap(bookmarks.first)
        XCTAssertEqual(link.kind, .link)
        XCTAssertEqual(link.urlString, "https://example.com/keep-me")
        XCTAssertEqual(link.normalizedURLString, "https://example.com/keep-me")
        XCTAssertEqual(link.title, "Keep Me")
        XCTAssertEqual(link.snippetBody, "")
        XCTAssertFalse(link.isFavorite)
        XCTAssertEqual(summary.newCount, 1)
        XCTAssertEqual(summary.duplicateCount, 0)
        XCTAssertEqual(summary.restoredCount, 0)
        XCTAssertEqual(summary.failedLines.count, 1)
        XCTAssertTrue(
            try XCTUnwrap(summary.failedLines.first)
                .localizedCaseInsensitiveContains("00000000-0000-0000-0000-0000000000F1")
        )
    }

    func testImportDoesNotTrapWhenLibraryHoldsEqualIDRecords() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let snippetID = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-0000000000A1"))
        let collectionID = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-0000000000A2"))
        let created = Date(timeIntervalSince1970: 1)
        for _ in 0..<2 {
            let clone = Bookmark(id: snippetID, urlString: "", normalizedURLString: "", createdAt: created)
            clone.kind = .text
            clone.snippetBody = "Cloned by an import on two devices"
            context.insert(clone)
            context.insert(BookmarkCollection(id: collectionID, name: "Cloned", sortPosition: 0, createdAt: created))
        }
        try context.save()
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03.000Z",
          "collections": [
            {
              "id": "00000000-0000-0000-0000-0000000000A2",
              "name": "Cloned",
              "sortPosition": 0,
              "createdAt": "1970-01-01T00:00:01.000Z",
              "modifiedAt": "1970-01-01T00:00:01.000Z"
            }
          ],
          "bookmarks": [],
          "snippets": [
            {
              "id": "00000000-0000-0000-0000-0000000000A1",
              "title": "Cloned",
              "body": "Cloned by an import on two devices",
              "sourceUrl": null,
              "isFavorite": false,
              "collectionID": "00000000-0000-0000-0000-0000000000A2",
              "createdAt": "1970-01-01T00:00:01.000Z",
              "modifiedAt": "1970-01-01T00:00:01.000Z",
              "deletedAt": null,
              "lastOpenedAt": null
            }
          ]
        }
        """

        let summary = try LibraryImportService(context: context).importJSON(Data(json.utf8))

        XCTAssertEqual(summary.duplicateCount, 1)
        XCTAssertEqual(summary.newCount, 0)
    }

    func testImportPrefersTheActiveCopyOfAnEqualIDPair() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let context = container.mainContext
        let id = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-0000000000B1"))
        let url = "https://example.com/pair"
        let created = Date(timeIntervalSince1970: 1)
        let deletedCopy = Bookmark(id: id, urlString: url, normalizedURLString: url, createdAt: created)
        deletedCopy.deletedAt = Date(timeIntervalSince1970: 2)
        context.insert(deletedCopy)
        context.insert(Bookmark(id: id, urlString: url, normalizedURLString: url, createdAt: created))
        try context.save()
        let json = """
        {
          "version": 1,
          "exportedAt": "1970-01-01T00:00:03Z",
          "collections": [],
          "bookmarks": [
            {
              "id": "00000000-0000-0000-0000-0000000000B1",
              "urlString": "https://example.com/pair",
              "normalizedURLString": "https://example.com/pair",
              "title": "Pair",
              "domain": "example.com",
              "isFavorite": false,
              "collectionID": null,
              "createdAt": "1970-01-01T00:00:01Z",
              "modifiedAt": "1970-01-01T00:00:02Z",
              "deletedAt": null
            }
          ]
        }
        """

        let summary = try LibraryImportService(context: context).importJSON(Data(json.utf8))

        XCTAssertEqual(summary.duplicateCount, 1)
        XCTAssertEqual(summary.restoredCount, 0)
    }

    func testTextImportRestoreKeepsOrganization() throws {
        let container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        container.mainContext.insert(reading)
        let repository = BookmarkRepository(context: container.mainContext)
        let saved = try createdBookmark(from: repository.save(
            url: "https://example.com/restored",
            collection: reading,
            favorite: true
        ))
        try repository.softDelete(saved)
        let service = LibraryImportService(context: container.mainContext)

        let summary = try service.importText("https://example.com/restored")

        XCTAssertEqual(summary.restoredCount, 1)
        XCTAssertNil(saved.deletedAt)
        XCTAssertEqual(saved.collection?.id, reading.id)
        XCTAssertTrue(saved.isFavorite)
    }

    private func createdBookmark(from result: SaveResult) throws -> Bookmark {
        guard case let .created(bookmark) = result else {
            throw TestError.unexpectedSaveResult
        }
        return bookmark
    }

    private enum TestError: Error {
        case unexpectedSaveResult
    }
}

