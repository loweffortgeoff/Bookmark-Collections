import Foundation
import ImageIO
import UniformTypeIdentifiers

extension MyTucksCache {
    static func project(_ bookmarks: [Bookmark], _ folders: [BookmarkCollection], now: Date) -> Self {
        var cache = Self()
        for folder in folders {
            cache.collections[folder.id] = Folder(name: folder.name)
        }
        var budget = 2 * 1024 * 1024
        let active = bookmarks.filter { $0.deletedAt == nil }.sorted {
            $0.createdAt == $1.createdAt ? $0.id.uuidString < $1.id.uuidString : $0.createdAt > $1.createdAt
        }
        for item in active {
            let id = item.id
            guard cache.items[id] == nil else { continue }
            var selected = false
            if cache.recent.count < 6 {
                cache.recent.append(id)
                selected = true
            }
            if cache.favorites.count < 6 && item.isFavorite {
                cache.favorites.append(id)
                selected = true
            }
            if cache.forgotten.count < 6 && UntuckRules.isForgotten(item, now: now) {
                cache.forgotten.append(id)
                selected = true
            }
            if let key = item.collection?.id, let count = cache.collections[key]?.ids.count, count < 6 {
                cache.collections[key]?.ids.append(id)
                selected = true
            }
            guard selected else { continue }
            var title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            if title.isEmpty || title.contains("://") || (item.kind == .text && title == item.snippetBody) {
                title = item.domain
            }
            var row = Row(id: id, kind: item.kind.rawValue, title: String(title.prefix(64)))
            if budget > 0, let data = item.previewImageData ?? item.faviconData,
               let thumb = thumbnail(data), thumb.count <= budget {
                row.thumbnail = thumb
                budget -= thumb.count
            }
            cache.items[id] = row
        }
        return cache
    }

    private static func thumbnail(_ data: Data) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 144
        ]
        let output = NSMutableData()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let target = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        return CGImageDestinationFinalize(target) ? output as Data : nil
    }
}
