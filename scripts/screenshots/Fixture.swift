// Compiled only in the temporary screenshot build.
import Foundation
import SwiftData

@MainActor
enum ScreenshotFixture {
    static func seedIfEmpty(_ context: ModelContext) throws {
        if try context.fetchCount(FetchDescriptor<Bookmark>()) == 0 { try seed(context) }
    }

    static func seed(_ context: ModelContext) throws {
        func read(_ name: String, _ ext: String) throws -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: ext) else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try Data(contentsOf: url)
        }

        let report = try LibraryImportService(context: context).importJSON(read("Capture", "json"))
        let previews = try PropertyListDecoder().decode(
            [String: [String: Data]].self, from: read("Previews", "plist")
        )
        let items = try context.fetch(FetchDescriptor<Bookmark>())
        let collections = try context.fetchCount(FetchDescriptor<BookmarkCollection>())
        precondition(report.failedLines.isEmpty && items.count == 32 && collections == 4)
        precondition(items.filter(\.isFavorite).count == 10 && items.allSatisfy { $0.deletedAt == nil })
        for item in items where !item.urlString.isEmpty {
            guard let metadata = previews[item.urlString], let photo = metadata["photo"] else {
                preconditionFailure("Missing screenshot metadata")
            }
            item.faviconData = metadata["icon"]
            item.previewImageData = photo
            item.metadataState = .ready
        }
        try context.save()
    }
}
