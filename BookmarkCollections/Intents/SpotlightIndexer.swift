import CoreSpotlight
import Foundation
import OSLog
import SwiftData
import UniformTypeIdentifiers

private let spotlightLogger = Logger(
    subsystem: "com.loweffortapps.BookmarkCollections",
    category: "Spotlight"
)

/// Builds Tucked's Spotlight items by hand, so the item identifier is the
/// bookmark id and a tap routes to `.focusBookmark` (not to the browser).
enum SpotlightIndexer {
    static let domainIdentifier = "bookmark"
    static let descriptionLimit = 200
    static let thumbnailPixelSize = 300
    static let indexedIDsKey = "tucked.spotlight.indexedIDs"

    /// What one Spotlight item needs, copied off the SwiftData model on the
    /// main actor so the image work and indexing can run elsewhere.
    struct Record: Sendable {
        let id: UUID
        let title: String
        let contentDescription: String?
        let recognizedText: String?
        let keywords: [String]
        let contentType: UTType
        /// The row to load image bytes from in the background. Image data is
        /// external storage, so reading it on the main actor would hit disk.
        let modelID: PersistentIdentifier
        let entity: BookmarkAppEntity
    }

    /// One record per active bookmark id (the oldest row). Deleted rows are
    /// skipped. Each collection's item count is computed once.
    @MainActor
    static func records(for bookmarks: [Bookmark]) -> [Record] {
        let active = bookmarks
            .filter { $0.deletedAt == nil }
            .sorted { $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.id.uuidString < $1.id.uuidString }
        var seen = Set<UUID>()
        var collections: [PersistentIdentifier: CollectionAppEntity] = [:]
        return active.filter { seen.insert($0.id).inserted }.map { bookmark in
            let collection = bookmark.collection.map { model in
                if let cached = collections[model.persistentModelID] { return cached }
                let entity = CollectionAppEntity(model)
                collections[model.persistentModelID] = entity
                return entity
            }
            let recognizedText: String? = if bookmark.kind == .image,
                                             let text = bookmark.recognizedText?.trimmingCharacters(in: .whitespacesAndNewlines),
                                             !text.isEmpty {
                text
            } else {
                nil
            }
            return Record(
                id: bookmark.id,
                title: BookmarkAppEntity.displayTitle(for: bookmark),
                contentDescription: description(for: bookmark),
                recognizedText: recognizedText,
                keywords: keywords(for: bookmark),
                contentType: contentType(for: bookmark),
                modelID: bookmark.persistentModelID,
                entity: BookmarkAppEntity(bookmark, collection: collection)
            )
        }
    }

    @MainActor
    static func items(for bookmarks: [Bookmark]) -> [CSSearchableItem] {
        let byID = Dictionary(bookmarks.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        return records(for: bookmarks).map { record in
            let bookmark = byID[record.modelID]
            return item(for: record, imageData: bookmark?.previewImageData ?? bookmark?.faviconData)
        }
    }

    /// The stored preview or favicon bytes for one row, read in `context`.
    static func storedImageData(for modelID: PersistentIdentifier, in context: ModelContext) -> Data? {
        guard let bookmark = context.model(for: modelID) as? Bookmark else { return nil }
        return bookmark.previewImageData ?? bookmark.faviconData
    }

    /// Thumbnails come only from image data already stored; nothing is fetched.
    static func item(for record: Record, imageData: Data?) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: record.contentType)
        attributes.title = record.title
        attributes.contentDescription = record.contentDescription
        if let recognizedText = record.recognizedText, !recognizedText.isEmpty {
            attributes.textContent = recognizedText
        }
        attributes.keywords = record.keywords
        if let imageData {
            attributes.thumbnailData = ImageDownsampler.downsample(
                imageData,
                maximumPixelSize: thumbnailPixelSize,
                encoding: .jpegUnlessTransparent
            )
        }
        let item = CSSearchableItem(
            uniqueIdentifier: record.id.uuidString,
            domainIdentifier: domainIdentifier,
            attributeSet: attributes
        )
        item.associateAppEntity(record.entity, priority: 0)
        return item
    }

    static func staleIdentifiers(previous: Set<String>, current: Set<String>) -> [String] {
        previous.subtracting(current).sorted()
    }

    /// Indexes the current active library, then removes only the items that
    /// are gone, so a suspended process never leaves Spotlight empty. The
    /// first run (no stored id list) clears the domain first.
    @MainActor
    static func reindexAll(context: ModelContext, defaults: UserDefaults = .standard) async {
        let bookmarks = (try? context.fetch(FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.deletedAt == nil }
        ))) ?? []
        let records = records(for: bookmarks)
        let current = Set(records.map(\.id.uuidString))
        let previous = (defaults.array(forKey: indexedIDsKey) as? [String]).map(Set.init)
        let container = context.container
        do {
            try await Task.detached(priority: .utility) {
                let index = CSSearchableIndex.default()
                if previous == nil {
                    try await index.deleteSearchableItems(withDomainIdentifiers: [domainIdentifier])
                }
                // Image bytes load and downsample here, one row at a time.
                let background = ModelContext(container)
                let items = records.map { record in
                    item(for: record, imageData: storedImageData(for: record.modelID, in: background))
                }
                if !items.isEmpty {
                    try await index.indexSearchableItems(items)
                }
                let stale = staleIdentifiers(previous: previous ?? [], current: current)
                if !stale.isEmpty {
                    try await index.deleteSearchableItems(withIdentifiers: stale)
                }
            }.value
            defaults.set(Array(current), forKey: indexedIDsKey)
            spotlightLogger.info("Indexed \(records.count, privacy: .public) bookmarks")
        } catch {
            spotlightLogger.error("Spotlight reindex failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    @MainActor
    private static func contentType(for bookmark: Bookmark) -> UTType {
        switch bookmark.kind {
        case .link: .url
        case .image: .image
        case .text: .text
        }
    }

    /// Domain, or the snippet's first 200 characters.
    @MainActor
    private static func description(for bookmark: Bookmark) -> String? {
        if bookmark.kind == .text, !bookmark.snippetBody.isEmpty {
            return String(bookmark.snippetBody.prefix(descriptionLimit))
        }
        return bookmark.domain.isEmpty ? nil : bookmark.domain
    }

    /// Domain, URL host and path, and collection name.
    @MainActor
    private static func keywords(for bookmark: Bookmark) -> [String] {
        var keywords = [bookmark.domain]
        if let url = URL(string: bookmark.urlString) {
            keywords.append(url.host() ?? "")
            let path = url.path()
            if path != "/" { keywords.append(path) }
        }
        keywords.append(bookmark.collection?.name ?? "")
        var seen = Set<String>()
        return keywords.filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}

/// Keeps Spotlight in step with the library. Every trigger (launch, return
/// to foreground, any SwiftData save, a CloudKit import) asks for a reindex;
/// requests are debounced to one run per 2 seconds, and runs never overlap.
@MainActor
final class SpotlightSync {
    static let shared = SpotlightSync()
    static let debounce: Duration = .seconds(2)

    private var pending: Task<Void, Never>?
    private var running: Task<Void, Never>?
    private var saveObserver: NSObjectProtocol?
    private var pauseCount = 0
    /// A reindex was asked for while paused; it runs once on the last resume.
    private(set) var requestedWhilePaused = false

    /// Holds reindexes while a long run of saves is in progress (the OCR
    /// backfill saves once per image). Pair every call with `resume()`.
    func pause() {
        pauseCount += 1
        if pending != nil {
            pending?.cancel()
            pending = nil
            requestedWhilePaused = true
        }
    }

    /// Ends a pause. The last resume runs one reindex if any was asked for.
    func resume() {
        guard pauseCount > 0 else { return }
        pauseCount -= 1
        guard pauseCount == 0, requestedWhilePaused else { return }
        requestedWhilePaused = false
        schedule()
    }

    /// Covers in-app and intent edits, and Share Extension saves seen on the
    /// next launch or foreground.
    func start() {
        guard saveObserver == nil else { return }
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { SpotlightSync.shared.schedule() }
        }
        schedule()
    }

    func schedule() {
        guard saveObserver != nil else { return }
        guard pauseCount == 0 else {
            requestedWhilePaused = true
            return
        }
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled else { return }
            // A run already in flight finishes first, so an older index call
            // can never land after a newer one.
            await self.running?.value
            guard !Task.isCancelled, let container = LibraryStore.shared else { return }
            let run = Task { @MainActor in
                await SpotlightIndexer.reindexAll(context: container.mainContext)
            }
            self.running = run
            await run.value
        }
    }
}
