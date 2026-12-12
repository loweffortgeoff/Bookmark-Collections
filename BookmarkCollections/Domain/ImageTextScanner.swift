import Foundation
import SwiftData

/// Background on-device text scanner for image bookmarks. App-only; modelled on
/// `MetadataEnricher`. Reads external-storage image bytes and runs Vision off
/// the main actor, writing `recognizedText` without touching `modifiedAt`.
@MainActor
struct ImageTextScanner {
    static let batchLimit = 3

    let context: ModelContext
    var recognize: @Sendable (Data) async -> String = ImageTextRecognizer.recognizeText(in:)

    /// Scans up to `limit` active `.image` bookmarks whose `recognizedText` is
    /// still `nil`, oldest first. Returns the number of bookmarks updated so a
    /// caller can loop in small batches until `0`.
    func scanPending(limit: Int = batchLimit) async throws -> Int {
        try Task.checkCancellation()
        guard limit > 0 else { return 0 }

        let imageKind = Bookmark.Kind.image.rawValue
        var descriptor = FetchDescriptor<Bookmark>(
            predicate: #Predicate {
                $0.kindRawValue == imageKind
                    && $0.deletedAt == nil
                    && $0.recognizedText == nil
            },
            sortBy: [
                SortDescriptor(\Bookmark.createdAt),
                SortDescriptor(\Bookmark.id)
            ]
        )
        descriptor.fetchLimit = limit
        let batch = try context.fetch(descriptor)
        guard !batch.isEmpty else { return 0 }

        let container = context.container
        var scanned = 0
        for bookmark in batch {
            try Task.checkCancellation()
            guard Self.isActiveUnscannedImage(bookmark) else { continue }

            let modelID = bookmark.persistentModelID
            let recognize = self.recognize
            let text = await Self.recognizeStoredImage(
                modelID: modelID,
                container: container,
                recognize: recognize
            )
            // A cancelled scan must leave `recognizedText` nil so the image is
            // retried on the next foreground, never sealed as `""`.
            try Task.checkCancellation()
            guard try canApply(to: bookmark) else { continue }

            bookmark.recognizedText = text
            try context.save()
            scanned += 1
        }
        return scanned
    }

    /// Loops through pending image bookmarks in small batches until none
    /// remain or the task is cancelled.
    func scanAllPending(batchLimit: Int = ImageTextScanner.batchLimit) async throws {
        while !Task.isCancelled {
            let scanned = try await scanPending(limit: batchLimit)
            if scanned == 0 { break }
        }
    }

    static func isActiveUnscannedImage(_ bookmark: Bookmark) -> Bool {
        bookmark.modelContext != nil
            && !bookmark.isDeleted
            && bookmark.deletedAt == nil
            && bookmark.kind == .image
            && bookmark.recognizedText == nil
    }

    /// Reads the stored image bytes in a background context so external storage
    /// disk reads and Vision OCR stay off the main actor. Uses a fetch instead
    /// of `model(for:)` so a concurrently deleted row safely returns `nil`.
    nonisolated static func storedImageData(
        for modelID: PersistentIdentifier,
        in context: ModelContext
    ) -> Data? {
        var descriptor = FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.persistentModelID == modelID }
        )
        descriptor.fetchLimit = 1
        guard let bookmark = (try? context.fetch(descriptor))?.first,
              bookmark.deletedAt == nil else {
            return nil
        }
        return bookmark.previewImageData
    }

    nonisolated private static func recognizeStoredImage(
        modelID: PersistentIdentifier,
        container: ModelContainer,
        recognize: @Sendable (Data) async -> String
    ) async -> String {
        let background = ModelContext(container)
        guard let data = storedImageData(for: modelID, in: background), !data.isEmpty else {
            return ""
        }
        return await recognize(data)
    }

    private func canApply(to bookmark: Bookmark) throws -> Bool {
        guard Self.isActiveUnscannedImage(bookmark) else { return false }
        let id = bookmark.persistentModelID
        return try context.fetchCount(
            FetchDescriptor<Bookmark>(predicate: #Predicate { $0.persistentModelID == id })
        ) > 0
    }
}
