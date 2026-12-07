import ImageIO
import SwiftUI

/// A bookmark's favicon, decoded off the main thread at icon size and cached,
/// so scrolling cards never decode raw image data inside `body`.
struct FaviconThumbnail<Placeholder: View>: View {
    let bookmark: Bookmark
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var entry: FaviconCache.Entry?

    var body: some View {
        Group {
            switch entry ?? FaviconCache.shared.latest(for: bookmark.id) {
            case .image(let image)?:
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
            case .missing?, nil:
                placeholder()
            }
        }
        .task(id: cacheKey) { await load() }
    }

    private func load() async {
        let id = bookmark.id
        let key = cacheKey
        if let hit = FaviconCache.shared.entry(for: id, key: key) {
            entry = hit
            return
        }
        guard let data = bookmark.faviconData else {
            FaviconCache.shared.insert(.missing, for: id, key: key)
            entry = .missing
            return
        }
        let decoded = await Task.detached(priority: .userInitiated) {
            let result: FaviconCache.Entry = FaviconCache.decode(data).map { .image($0) } ?? .missing
            FaviconCache.shared.insert(result, for: id, key: key)
            return result
        }.value
        guard !Task.isCancelled else { return }
        entry = decoded
    }

    private var cacheKey: String {
        let refreshed = bookmark.lastMetadataRefreshAt?.timeIntervalSinceReferenceDate ?? 0
        return "\(bookmark.modifiedAt.timeIntervalSinceReferenceDate)-\(refreshed)"
    }
}

final class FaviconCache: @unchecked Sendable {
    enum Entry: @unchecked Sendable {
        case image(CGImage)
        case missing
    }

    private final class Box {
        let key: String
        let entry: Entry

        init(key: String, entry: Entry) {
            self.key = key
            self.entry = entry
        }
    }

    static let shared = FaviconCache()
    static let maximumPixelSize = 96

    private let cache: NSCache<NSUUID, Box> = {
        let cache = NSCache<NSUUID, Box>()
        cache.countLimit = 400
        return cache
    }()

    func entry(for id: UUID, key: String) -> Entry? {
        guard let box = cache.object(forKey: id as NSUUID), box.key == key else { return nil }
        return box.entry
    }

    func latest(for id: UUID) -> Entry? {
        cache.object(forKey: id as NSUUID)?.entry
    }

    func insert(_ entry: Entry, for id: UUID, key: String) {
        cache.setObject(Box(key: key, entry: entry), forKey: id as NSUUID)
    }

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
