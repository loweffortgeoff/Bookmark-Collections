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
@MainActor
struct SpotlightIndexer {
    static let domainIdentifier = "bookmark"
    static let descriptionLimit = 200
    static let thumbnailPixelSize = 300

    /// One item per active bookmark id (the oldest row). Deleted rows are
    /// skipped. Thumbnails come only from image data already stored; nothing
    /// is fetched.
    static func items(for bookmarks: [Bookmark]) -> [CSSearchableItem] {
        let active = bookmarks
            .filter { $0.deletedAt == nil }
            .sorted { $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.id.uuidString < $1.id.uuidString }
        var seen = Set<UUID>()
        return active.filter { seen.insert($0.id).inserted }.map(item(for:))
    }

    static func item(for bookmark: Bookmark) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: contentType(for: bookmark))
        attributes.title = BookmarkAppEntity.displayTitle(for: bookmark)
        attributes.contentDescription = description(for: bookmark)
        attributes.keywords = keywords(for: bookmark)
        if let imageData = bookmark.previewImageData ?? bookmark.faviconData {
            attributes.thumbnailData = ImageDownsampler.downsample(
                imageData,
                maximumPixelSize: thumbnailPixelSize,
                encoding: .jpegUnlessTransparent
            )
        }
        let item = CSSearchableItem(
            uniqueIdentifier: bookmark.id.uuidString,
            domainIdentifier: domainIdentifier,
            attributeSet: attributes
        )
        item.associateAppEntity(BookmarkAppEntity(bookmark), priority: 0)
        return item
    }

    /// Replaces every Tucked item with the current active library.
    static func reindexAll(context: ModelContext) async {
        let bookmarks = (try? context.fetch(FetchDescriptor<Bookmark>(
            predicate: #Predicate { $0.deletedAt == nil }
        ))) ?? []
        let items = items(for: bookmarks)
        let index = CSSearchableIndex.default()
        do {
            try await index.deleteSearchableItems(withDomainIdentifiers: [domainIdentifier])
            if !items.isEmpty {
                try await index.indexSearchableItems(items)
            }
            spotlightLogger.info("Indexed \(items.count, privacy: .public) bookmarks")
        } catch {
            spotlightLogger.error("Spotlight reindex failed: \(error.localizedDescription, privacy: .public)")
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
/// requests are debounced to one run per 2 seconds.
@MainActor
final class SpotlightSync {
    static let shared = SpotlightSync()
    static let debounce: Duration = .seconds(2)

    private var pending: Task<Void, Never>?
    private var saveObserver: NSObjectProtocol?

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
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled, let container = LibraryStore.shared else { return }
            await SpotlightIndexer.reindexAll(context: container.mainContext)
        }
    }
}
