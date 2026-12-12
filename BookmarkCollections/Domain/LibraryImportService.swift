import Foundation
import SwiftData

@MainActor
struct LibraryImportService {
    let context: ModelContext

    // Backups arrive from producers that always write fractional seconds and
    // from producers that never do. `.iso8601` accepts only one of those, so
    // one unexpected date would fail the whole document. Both formatters are
    // configured once and never mutated, which `ISO8601DateFormatter` supports
    // across threads, so a backup with thousands of dates allocates neither.
    nonisolated(unsafe) private static let fractionalDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    nonisolated(unsafe) private static let wholeSecondDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    func importText(_ text: String) throws -> ImportSummary {
        let repository = BookmarkRepository(context: context)
        var summary = ImportSummary()

        // The lines before the free limit are already saved, so the limit
        // ends the loop and the summary reports what happened.
        lines: for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            do {
                switch try repository.save(url: NormalizedURL.userEntered(line), preserveOrganization: true) {
                case .created:
                    summary.newCount += 1
                case .updated:
                    summary.duplicateCount += 1
                case .restored:
                    summary.restoredCount += 1
                }
            } catch is BookmarkRepository.LimitError {
                summary.stoppedAtLimit = true
                break lines
            } catch {
                summary.failedLines.append(line)
            }
        }

        return summary
    }

    /// Saves web links dropped onto the library. New links join `collection`;
    /// links already saved keep their organization. Finder file URLs are
    /// skipped silently (image drop is separate work); other invalid URLs are
    /// reported without stopping the batch.
    func importDroppedURLs(_ urls: [URL], collection: BookmarkCollection? = nil) -> ImportSummary {
        let repository = BookmarkRepository(context: context)
        var summary = ImportSummary()

        for droppedURL in urls {
            // Safari's address bar drags a promised `.webloc` file next to the
            // web URL, and SwiftUI hands over the file. Read its link instead.
            let url: URL
            if droppedURL.isFileURL {
                guard let link = Self.weblocLink(at: droppedURL) else { continue }
                url = link
            } else {
                url = droppedURL
            }
            do {
                switch try repository.save(
                    url: url.absoluteString,
                    collection: collection,
                    favorite: false,
                    preserveOrganization: true
                ) {
                case .created:
                    summary.newCount += 1
                case .updated:
                    summary.duplicateCount += 1
                case .restored:
                    summary.restoredCount += 1
                }
            } catch is BookmarkRepository.LimitError {
                summary.stoppedAtLimit = true
                break
            } catch {
                summary.failedLines.append(url.absoluteString)
            }
        }

        return summary
    }

    /// The web link inside a `.webloc` file, or nil for any other file.
    nonisolated static func weblocLink(at fileURL: URL) -> URL? {
        guard fileURL.pathExtension.lowercased() == "webloc",
              let data = try? Data(contentsOf: fileURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let string = plist["URL"] as? String,
              let link = URL(string: string),
              !link.isFileURL
        else { return nil }
        return link
    }

    func importJSON(_ data: Data) throws -> ImportSummary {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            if let date = Self.fractionalDateFormatter.date(from: value) { return date }
            if let date = Self.wholeSecondDateFormatter.date(from: value) { return date }
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "“\(value)” is not an ISO 8601 date."
                )
            )
        }
        let document = try decoder.decode(BackupDocument.self, from: data)
        guard document.version <= BackupDocument.currentVersion else {
            throw BackupDocument.Error.unsupportedVersion(document.version)
        }

        var summary = ImportSummary()
        let existingBookmarks = try context.fetch(FetchDescriptor<Bookmark>())
        try JSONImportPreflight.assertCanImport(document, existingBookmarks: existingBookmarks)
        let existingCollections = try context.fetch(FetchDescriptor<BookmarkCollection>())
        // Equal-id records can exist after an import runs on two devices before sync.
        var collectionsByID = Dictionary(existingCollections.map { ($0.id, $0) },
                                         uniquingKeysWith: { first, _ in first })

        for record in document.collections {
            let collection: BookmarkCollection
            if let existing = collectionsByID[record.id] {
                guard existing.modifiedAt <= record.modifiedAt else { continue }
                collection = existing
            } else {
                collection = BookmarkCollection(
                    id: record.id,
                    name: record.name,
                    sortPosition: record.sortPosition,
                    createdAt: record.createdAt,
                    modifiedAt: record.modifiedAt,
                    symbolName: record.symbolName
                )
                context.insert(collection)
                collectionsByID[record.id] = collection
            }
            collection.name = record.name
            collection.symbolName = BookmarkCollection.normalizedSymbolName(record.symbolName)
            collection.sortPosition = record.sortPosition
            collection.createdAt = record.createdAt
            collection.modifiedAt = record.modifiedAt
        }

        var bookmarksByID = Dictionary(existingBookmarks.map { ($0.id, $0) },
                                       uniquingKeysWith: { first, second in
            first.deletedAt == nil || second.deletedAt != nil ? first : second
        })
        var bookmarksByNormalizedURL = Dictionary(
            grouping: existingBookmarks,
            by: \Bookmark.normalizedURLString
        )

        for record in document.bookmarks {
            let normalized: NormalizedURL
            do {
                normalized = try NormalizedURL(record.urlString)
            } catch {
                summary.failedLines.append(record.urlString)
                continue
            }

            let bookmark: Bookmark
            if let existing = bookmarksByID[record.id] {
                guard existing.kind == .link else {
                    summary.failedLines.append("Link \(record.id) collides with an existing image or snippet.")
                    continue
                }
                guard existing.modifiedAt <= record.modifiedAt else {
                    summary.duplicateCount += 1
                    continue
                }
                bookmark = existing
                if existing.deletedAt != nil && record.deletedAt == nil {
                    summary.restoredCount += 1
                } else {
                    summary.duplicateCount += 1
                }
            } else {
                bookmark = Bookmark(
                    id: record.id,
                    urlString: record.urlString,
                    normalizedURLString: normalized.string,
                    createdAt: record.createdAt,
                    modifiedAt: record.modifiedAt
                )
                context.insert(bookmark)
                bookmarksByID[record.id] = bookmark
                if bookmarksByNormalizedURL[normalized.string]?.isEmpty == false {
                    summary.duplicateCount += 1
                } else {
                    summary.newCount += 1
                }
                bookmarksByNormalizedURL[normalized.string, default: []].append(bookmark)
            }

            bookmark.urlString = record.urlString
            bookmark.normalizedURLString = normalized.string
            bookmark.title = record.title
            bookmark.domain = record.domain
            bookmark.isFavorite = record.isFavorite
            bookmark.collection = record.collectionID.flatMap { collectionsByID[$0] }
            bookmark.createdAt = record.createdAt
            bookmark.modifiedAt = record.modifiedAt
            bookmark.deletedAt = record.deletedAt
            bookmark.lastOpenedAt = [bookmark.lastOpenedAt, record.lastOpenedAt].compactMap { $0 }.max()
            bookmark.faviconData = nil
            bookmark.previewImageData = nil
            bookmark.metadataState = .pending
            bookmark.lastMetadataRefreshAt = nil
        }

        for record in document.snippets {
            let body = record.body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { continue }

            let existing = bookmarksByID[record.id]

            // A hand-edited or concatenated file can reuse one id for both a
            // link and a snippet. Rewriting the link in place would destroy its
            // URL, so the snippet is reported instead of applied.
            if let existing, existing.kind != .text {
                summary.failedLines.append("Snippet \(record.id) collides with an existing bookmark.")
                continue
            }

            if let existing {
                guard existing.modifiedAt <= record.modifiedAt else {
                    summary.duplicateCount += 1
                    continue
                }
                if existing.deletedAt != nil && record.deletedAt == nil {
                    summary.restoredCount += 1
                } else {
                    summary.duplicateCount += 1
                }
            } else {
                summary.newCount += 1
            }

            let snippet = existing ?? Bookmark(
                id: record.id,
                urlString: "",
                normalizedURLString: "",
                createdAt: record.createdAt,
                modifiedAt: record.modifiedAt
            )
            snippet.kind = .text
            snippet.snippetBody = body
            snippet.title = BookmarkRepository.deriveSnippetTitle(record.title, body: body)
            // Glaze writes no domain for a snippet, so the host is always
            // derived from the source link here, never read from the backup.
            BookmarkRepository.applySource(record.sourceUrl, to: snippet)
            snippet.normalizedURLString = ""
            snippet.isFavorite = record.isFavorite
            snippet.collection = record.collectionID.flatMap { collectionsByID[$0] }
            snippet.createdAt = record.createdAt
            snippet.modifiedAt = record.modifiedAt
            snippet.deletedAt = record.deletedAt
            snippet.lastOpenedAt = [snippet.lastOpenedAt, record.lastOpenedAt].compactMap { $0 }.max()
            snippet.metadataState = .ready

            if existing == nil {
                context.insert(snippet)
                bookmarksByID[record.id] = snippet
            }
        }

        for record in document.images {
            // An image with no bytes cannot be shown. JSONImportPreflight skips it too.
            guard !record.imageData.isEmpty else { continue }

            let existing = bookmarksByID[record.id]
            if let existing, existing.kind != .image {
                summary.failedLines.append("Image \(record.id) collides with an existing link or snippet.")
                continue
            }

            if let existing {
                guard existing.modifiedAt <= record.modifiedAt else {
                    summary.duplicateCount += 1
                    continue
                }
                if existing.deletedAt != nil && record.deletedAt == nil {
                    summary.restoredCount += 1
                } else {
                    summary.duplicateCount += 1
                }
            } else {
                summary.newCount += 1
            }

            let image = existing ?? Bookmark(
                id: record.id,
                urlString: "",
                normalizedURLString: "",
                createdAt: record.createdAt,
                modifiedAt: record.modifiedAt
            )
            image.kind = .image
            image.urlString = ""
            image.normalizedURLString = ""
            image.domain = ""
            image.title = BookmarkRepository.deriveImageTitle(record.title, savedAt: record.createdAt)
            // The backup holds the stored bytes, already downsampled.
            image.previewImageData = record.imageData
            image.faviconData = nil
            // The scanner fills the text without changing modifiedAt, so a
            // backup made before the scan has nil at an equal date. Keep the
            // scanned text then; nil with no text leaves it for the scanner.
            image.recognizedText = record.recognizedText ?? existing?.recognizedText
            image.isFavorite = record.isFavorite
            image.collection = record.collectionID.flatMap { collectionsByID[$0] }
            image.createdAt = record.createdAt
            image.modifiedAt = record.modifiedAt
            image.deletedAt = record.deletedAt
            image.lastOpenedAt = [image.lastOpenedAt, record.lastOpenedAt].compactMap { $0 }.max()
            image.metadataState = .ready

            if existing == nil {
                context.insert(image)
                bookmarksByID[record.id] = image
            }
        }

        try context.save()
        try BookmarkRepository(context: context).reconcileDuplicates()
        return summary
    }
}
