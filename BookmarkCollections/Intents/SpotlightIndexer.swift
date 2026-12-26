import CryptoKit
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

    /// What one Spotlight item needs, copied off the SwiftData model on the
    /// owning context before building searchable items.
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

    struct Client: Sendable {
        let reset: @Sendable () async throws -> Void
        let index: @Sendable ([CSSearchableItem]) async throws -> Void
        let delete: @Sendable ([String]) async throws -> Void

        static let live = Client(reset: {
            try await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domainIdentifier])
        }, index: {
            try await CSSearchableIndex.default().indexSearchableItems($0)
        }, delete: {
            try await CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: $0)
        })
    }

    // Only digests and public identifiers go to the local cache. Never persist
    // the source text, thumbnails or SwiftData identifiers here.
    private struct State: Codable {
        let version: String
        let rebuilt: Date
        var digests: [String: Data]

        func save(to url: URL) throws {
            try PropertyListEncoder().encode(self).write(to: url, options: .atomic)
        }

        static func load(from url: URL) throws -> Self? {
            do {
                let data = try Data(contentsOf: url)
                guard let state = try? PropertyListDecoder().decode(Self.self, from: data),
                      state.digests.allSatisfy({ UUID(uuidString: $0.key)?.uuidString == $0.key &&
                          ($0.value.isEmpty || $0.value.count == SHA256.byteCount) }) else { return nil }
                return state
            } catch CocoaError.fileReadNoSuchFile {
                return nil
            }
        }
    }

    // Ordered, length-delimited values keep nil distinct from an empty field.
    // Include all associated entity values, even those absent from the card.
    private static func digest(_ record: Record, artwork: Data?) throws -> Data {
        let entity = record.entity
        let group = entity.collection
        let fields: [String?] = [
            record.title, record.contentDescription, record.recognizedText, record.contentType.identifier,
            entity.title, entity.url?.absoluteString, entity.domain, entity.kind.rawValue,
            String(entity.isFavorite), String(entity.createdAt.timeIntervalSinceReferenceDate.bitPattern),
            String(entity.modifiedAt.timeIntervalSinceReferenceDate.bitPattern),
            entity.lastOpenedAt.map { String($0.timeIntervalSinceReferenceDate.bitPattern) },
            entity.snippetBody, group?.id.uuidString, group?.name, group.map { String($0.itemCount) },
            group.map { String($0.createdAt.timeIntervalSinceReferenceDate.bitPattern) }
        ]
        var hash = SHA256()
        hash.update(data: try JSONEncoder().encode(fields + record.keywords))
        if let artwork { hash.update(data: artwork) }
        return Data(hash.finalize())
    }

    /// Called serially by SpotlightSync. A fresh context sees committed saves
    /// from Share, intents and CloudKit without touching the UI's model graph.
    static func reconcile(
        container: ModelContainer, stateURL: URL, client: Client,
        now: Date = .now, force: Bool = false, legacyIDs: [String]? = nil,
        fetch: @Sendable (ModelContext) throws -> [Bookmark] = {
            try $0.fetch(FetchDescriptor<Bookmark>(predicate: #Predicate { $0.deletedAt == nil }))
        }
    ) async throws {
        var previous = try State.load(from: stateURL)
        // 1.4 knows the IDs but not their content. Upsert before deleting
        // anything so an interrupted upgrade preserves working results.
        if previous == nil, let legacyIDs,
           legacyIDs.allSatisfy({ UUID(uuidString: $0)?.uuidString == $0 }) {
            previous = State(version: "", rebuilt: .distantPast,
                             digests: Dictionary(uniqueKeysWithValues: Set(legacyIDs).map { ($0, Data()) }))
        }
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
            + "/" + ProcessInfo.processInfo.operatingSystemVersionString
        let age = previous.map { now.timeIntervalSince($0.rebuilt) } ?? .infinity
        let full = force || previous?.version != version || age < 0 || age >= 7 * 86400
        var next = State(version: version, rebuilt: full ? now : previous?.rebuilt ?? now, digests: [:])
        let context = ModelContext(container)
        let bookmarks = try fetch(context)
        var changed: [CSSearchableItem] = []
        for record in records(for: bookmarks) {
            let id = record.id.uuidString
            let data = storedImageData(for: record.modelID, in: context)
            let fingerprint = try digest(record, artwork: data)
            next.digests[id] = fingerprint
            if full || previous?.digests[id] != fingerprint {
                changed.append(item(for: record, imageData: data))
            }
        }
        let stale = staleIdentifiers(previous: previous.map { Set($0.digests.keys) } ?? [],
                                     current: Set(next.digests.keys))
        guard full || !changed.isEmpty || !stale.isEmpty else { return }

        // A failed batch can still have written some items. Remember affected
        // IDs as unknown before submission so even reverted edits and newly
        // deleted rows are reconciled on retry. Keep old IDs until deletion succeeds.
        if var pending = previous {
            for item in changed { pending.digests[item.uniqueIdentifier] = Data() }
            for id in stale { pending.digests[id] = Data() }
            try pending.save(to: stateURL)
        } else {
            // No trusted inventory. Only reset after the complete fetch succeeded.
            try await client.reset()
        }
        if !changed.isEmpty { try await client.index(changed) }
        if !stale.isEmpty { try await client.delete(stale) }
        try next.save(to: stateURL)
    }

    @MainActor
    static func refresh(container: ModelContainer) async {
        do {
            try await Task.detached(priority: .utility) {
                let url = URL.cachesDirectory.appending(path: "spotlight-v1.plist")
                let key = "tucked.spotlight.indexedIDs"
                let legacy = UserDefaults.standard.stringArray(forKey: key)
                try await reconcile(container: container, stateURL: url, client: .live, legacyIDs: legacy)
                if legacy != nil { UserDefaults.standard.removeObject(forKey: key) }
            }.value
        } catch {
            spotlightLogger.error("Spotlight refresh failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func contentType(for bookmark: Bookmark) -> UTType {
        switch bookmark.kind {
        case .link: .url
        case .image: .image
        case .text: .text
        }
    }

    /// Domain, or the snippet's first 200 characters.
    private static func description(for bookmark: Bookmark) -> String? {
        if bookmark.kind == .text, !bookmark.snippetBody.isEmpty {
            return String(bookmark.snippetBody.prefix(descriptionLimit))
        }
        return bookmark.domain.isEmpty ? nil : bookmark.domain
    }

    /// Domain, URL host and path, and collection name.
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
    private let delay: Duration
    private let refresh: @MainActor () async -> Void

    init(delay: Duration = .seconds(2), refresh: @escaping @MainActor () async -> Void = {
        guard let container = LibraryStore.shared else { return }
        await SpotlightIndexer.refresh(container: container)
    }) {
        self.delay = delay
        self.refresh = refresh
    }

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
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.schedule() }
        }
        schedule()
    }

    func stop() {
        pending?.cancel()
        pending = nil
        if let saveObserver { NotificationCenter.default.removeObserver(saveObserver) }
        saveObserver = nil
    }

    func waitUntilIdle() async {
        await pending?.value
    }

    func schedule() {
        guard saveObserver != nil else { return }
        guard pauseCount == 0 else {
            requestedWhilePaused = true
            return
        }
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: self.delay)
            guard !Task.isCancelled else { return }
            // A run already in flight finishes first, so an older index call
            // can never land after a newer one.
            await self.running?.value
            guard !Task.isCancelled else { return }
            let run = Task { @MainActor in
                await self.refresh()
            }
            self.running = run
            await run.value
        }
    }
}
