import Foundation
import SwiftData

/// One image to import. `data` is nil when the source could not be read.
/// `label` names the item in the summary's failed lines.
struct ImageImportItem: Sendable {
    let data: Data?
    let title: String?
    let label: String
}

/// Saves images from the file picker, Photos, the clipboard and drops
/// through the same downsample-and-store path the Share extension uses.
@MainActor
struct ImageImportService {
    let context: ModelContext

    /// Reads one file at a time, so a large pick never holds every file in
    /// memory and reading stops at the free limit.
    func importImages(at urls: [URL], into collection: BookmarkCollection? = nil) throws -> ImportSummary {
        var batch = Batch()
        for url in urls {
            guard save(Self.item(at: url), into: collection, batch: &batch) else { break }
        }
        return batch.summary
    }

    private static func item(at url: URL) -> ImageImportItem {
        let needsScope = url.startAccessingSecurityScopedResource()
        defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
        return ImageImportItem(
            data: try? Data(contentsOf: url),
            title: url.deletingPathExtension().lastPathComponent,
            label: url.lastPathComponent
        )
    }

    /// One unreadable item must not cost the rest of the batch, so a
    /// failure is recorded and the batch continues. A nil title gets the
    /// repository's fallback title.
    func importItems(_ items: [ImageImportItem], into collection: BookmarkCollection?) -> ImportSummary {
        var batch = Batch()
        for item in items {
            guard save(item, into: collection, batch: &batch) else { break }
        }
        return batch.summary
    }

    /// Loads and saves one item at a time, so a large Photos batch never
    /// holds every original in memory. Loading stops at the free limit.
    func importItems(
        count: Int,
        into collection: BookmarkCollection?,
        load: (Int) async -> ImageImportItem
    ) async -> ImportSummary {
        var batch = Batch()
        for index in 0..<count {
            let item = await load(index)
            guard save(item, into: collection, batch: &batch) else { break }
        }
        return batch.summary
    }

    private struct Batch {
        var summary = ImportSummary()
        var untitledCount = 0
    }

    /// Saves one item into the batch. Returns false once the free limit
    /// stops the batch; the items before it stay saved.
    private func save(_ item: ImageImportItem, into collection: BookmarkCollection?, batch: inout Batch) -> Bool {
        guard let data = item.data, ImageDownsampler.isValidImage(data) else {
            batch.summary.failedLines.append(item.label)
            return true
        }

        // A batch saves within one minute, so the 2nd and later untitled
        // images get a number to keep their titles unique.
        var title = item.title ?? ""
        if item.title == nil {
            batch.untitledCount += 1
            if batch.untitledCount > 1 {
                title = BookmarkRepository.deriveImageTitle(nil, savedAt: Date()) + " (\(batch.untitledCount))"
            }
        }

        do {
            try BookmarkRepository(context: context).saveImage(
                data: ImageDownsampler.downsampleForStorage(data),
                title: title,
                collection: collection
            )
            batch.summary.newCount += 1
        } catch is BookmarkRepository.LimitError {
            batch.summary.stoppedAtLimit = true
            return false
        } catch {
            batch.summary.failedLines.append(item.label)
        }
        return true
    }
}
