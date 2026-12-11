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

    func importImages(at urls: [URL], into collection: BookmarkCollection? = nil) throws -> ImportSummary {
        let items = urls.map { url in
            let needsScope = url.startAccessingSecurityScopedResource()
            defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
            return ImageImportItem(
                data: try? Data(contentsOf: url),
                title: url.deletingPathExtension().lastPathComponent,
                label: url.lastPathComponent
            )
        }
        return importItems(items, into: collection)
    }

    /// One unreadable item must not cost the rest of the batch, so a
    /// failure is recorded and the batch continues. A nil title gets the
    /// repository's fallback title.
    func importItems(_ items: [ImageImportItem], into collection: BookmarkCollection?) -> ImportSummary {
        let repository = BookmarkRepository(context: context)
        var summary = ImportSummary()
        var untitledCount = 0

        for item in items {
            guard let data = item.data, ImageDownsampler.isValidImage(data) else {
                summary.failedLines.append(item.label)
                continue
            }

            // A batch saves within one minute, so the 2nd and later untitled
            // images get a number to keep their titles unique.
            var title = item.title ?? ""
            if item.title == nil {
                untitledCount += 1
                if untitledCount > 1 {
                    title = BookmarkRepository.deriveImageTitle(nil, savedAt: Date()) + " (\(untitledCount))"
                }
            }

            do {
                try repository.saveImage(
                    data: ImageDownsampler.downsampleForStorage(data),
                    title: title,
                    collection: collection
                )
                summary.newCount += 1
            } catch is BookmarkRepository.LimitError {
                // Earlier items are already saved; report the stop.
                summary.stoppedAtLimit = true
                return summary
            } catch {
                summary.failedLines.append(item.label)
            }
        }

        return summary
    }
}
