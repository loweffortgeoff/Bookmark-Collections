import AppIntents
import ImageIO
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Small previews for the rows a result card shows, keyed by bookmark id.
/// Built from the library rows inside the intent's `MainActor.run`, so
/// `BookmarkAppEntity` (and the Spotlight index that builds one per
/// bookmark) never carries image data. A snippet has a tight memory budget,
/// so only the visible rows get a preview, and each is downsampled.
enum SnippetThumbnails {
    /// About 40 points at 3x.
    static let maximumPixelSize = 120

    @MainActor
    static func make(for bookmarks: some Sequence<Bookmark>) -> [UUID: Data] {
        var thumbnails: [UUID: Data] = [:]
        for bookmark in bookmarks {
            guard let data = bookmark.previewImageData else { continue }
            let small = ImageDownsampler.downsample(
                data,
                maximumPixelSize: maximumPixelSize,
                encoding: .jpegUnlessTransparent
            )
            // `downsample` hands back the input when it fails. Skip it rather
            // than draw a full-size image in the card.
            guard small != data else { continue }
            thumbnails[bookmark.id] = small
        }
        return thumbnails
    }

    /// Thumbnails for the rows `BookmarkListSnippet` shows.
    @MainActor
    static func forList(_ bookmarks: [Bookmark]) -> [UUID: Data] {
        make(for: bookmarks.prefix(BookmarkListSnippet.visibleCount))
    }
}

/// A result card is drawn inside Tucked's process, which often runs in the
/// background with no window. There it gets the light default, so on a dark
/// Siri or Shortcuts card the text drew dark on dark (iPad, iOS simulator).
/// Apply the system appearance from the screen instead.
private struct SystemAppearance: ViewModifier {
    func body(content: Content) -> some View {
        #if canImport(UIKit)
        content.environment(
            \.colorScheme,
            UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light
        )
        #else
        content
        #endif
    }
}

// MARK: - Live cards (iOS 26 / macOS 26)

/// The live list card. The system may re-run `perform()` on any redraw
/// (after a row's Open Bookmark runs, for example), so it only reads: it
/// re-fetches the rows by id, which also drops a bookmark deleted since.
@available(iOS 26.0, macOS 26.0, *)
struct BookmarkListSnippetIntent: SnippetIntent {
    static let title: LocalizedStringResource = "Bookmark List Card"
    static let isDiscoverable = false

    @Parameter(title: "Bookmark IDs")
    var bookmarkIDs: [String]

    init() {}

    init(ids: [UUID]) {
        bookmarkIDs = ids.map(\.uuidString)
    }

    func perform() async throws -> some IntentResult & ShowsSnippetView {
        let ids = bookmarkIDs.compactMap(UUID.init(uuidString:))
        let (entities, thumbnails) = try await MainActor.run {
            let rows = try IntentLibrary.shared().activeBookmarks(ids: ids)
            return (rows.map(BookmarkAppEntity.init), SnippetThumbnails.forList(rows))
        }
        return .result(view: BookmarkListSnippet(bookmarks: entities, thumbnails: thumbnails, opensOnTap: true))
    }
}

/// The live one-bookmark card (Surprise Me). Read-only, as the list card.
@available(iOS 26.0, macOS 26.0, *)
struct BookmarkCardSnippetIntent: SnippetIntent {
    static let title: LocalizedStringResource = "Bookmark Card"
    static let isDiscoverable = false

    @Parameter(title: "Bookmark ID")
    var bookmarkID: String

    init() {}

    init(id: UUID) {
        bookmarkID = id.uuidString
    }

    @ViewBuilder
    private static func card(_ found: (entity: BookmarkAppEntity, thumbnail: Data?)?) -> some View {
        if let found {
            BookmarkCardSnippet(bookmark: found.entity, thumbnail: found.thumbnail, opensOnTap: true)
        } else {
            EmptyView()
        }
    }

    func perform() async throws -> some IntentResult & ShowsSnippetView {
        let id = UUID(uuidString: bookmarkID)
        let found = try await MainActor.run { () -> (entity: BookmarkAppEntity, thumbnail: Data?)? in
            guard let id, let row = try IntentLibrary.shared().activeBookmark(id: id) else { return nil }
            return (BookmarkAppEntity(row), SnippetThumbnails.make(for: [row])[row.id])
        }
        return .result(view: Self.card(found))
    }
}

// MARK: - Card views

/// One bookmark, shown inside Siri and Shortcuts after an intent runs.
struct BookmarkCardSnippet: View {
    let bookmark: BookmarkAppEntity
    var thumbnail: Data? = nil
    var opensOnTap = false

    var body: some View {
        BookmarkSnippetRow(bookmark: bookmark, thumbnail: thumbnail, showsExcerpt: true, opensOnTap: opensOnTap)
            .padding()
            .modifier(SystemAppearance())
    }
}

/// The first five bookmarks of a result, then "+N more".
struct BookmarkListSnippet: View {
    static let visibleCount = 5

    let bookmarks: [BookmarkAppEntity]
    var thumbnails: [UUID: Data] = [:]
    var opensOnTap = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(bookmarks.prefix(Self.visibleCount), id: \.id) { bookmark in
                BookmarkSnippetRow(
                    bookmark: bookmark, thumbnail: thumbnails[bookmark.id],
                    showsExcerpt: false, opensOnTap: opensOnTap
                )
            }
            if bookmarks.count > Self.visibleCount {
                Text("+\(bookmarks.count - Self.visibleCount) more")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .modifier(SystemAppearance())
    }
}

private struct BookmarkSnippetRow: View {
    let bookmark: BookmarkAppEntity
    let thumbnail: Data?
    let showsExcerpt: Bool
    let opensOnTap: Bool

    /// On a live card (iOS 26 / macOS 26), a tap runs Open Bookmark: a link
    /// opens in the browser, and an image or snippet opens in Tucked. On a
    /// static card a control runs no code, so the row stays plain there.
    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *), opensOnTap {
            Button(intent: OpenBookmarkIntent(bookmark: bookmark)) {
                content.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the bookmark.")
        } else {
            content
        }
    }

    private var content: some View {
        HStack(alignment: .top, spacing: 12) {
            leading
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(bookmark.title)
                    .font(.headline)
                    .lineLimit(2)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if showsExcerpt, let excerpt = bookmark.snippetBody, excerpt != bookmark.title {
                    Text(excerpt)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            Spacer(minLength: 0)
            if bookmark.isFavorite {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("Favorite")
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The preview when there is one, else the kind's symbol.
    @ViewBuilder
    private var leading: some View {
        if let image = thumbnailImage {
            Image(decorative: image, scale: 3)
                .resizable()
                .scaledToFill()
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            Image(systemName: bookmark.kind.systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 40)
        }
    }

    private var thumbnailImage: CGImage? {
        guard let thumbnail,
              let source = CGImageSourceCreateWithData(thumbnail as CFData, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Domain and collection, when present.
    private var detail: String? {
        let parts = [bookmark.domain, bookmark.collection?.name ?? ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

#if DEBUG
/// A card with one image, one link, and one snippet, for checking the row
/// layout in Xcode previews.
@MainActor
private enum SnippetPreviewData {
    static func gradientImage() -> Data? {
        let size = 600
        guard let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        let colors = [CGColor(red: 0.95, green: 0.45, blue: 0.2, alpha: 1),
                      CGColor(red: 0.3, green: 0.2, blue: 0.8, alpha: 1)] as CFArray
        guard let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: nil) else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size, y: size), options: [])
        guard let image = context.makeImage() else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    static func rows() -> [Bookmark] {
        let image = Bookmark(urlString: "", normalizedURLString: "")
        image.kind = .image
        image.title = "Image — Nov 10, 2026"
        image.previewImageData = gradientImage()

        let link = Bookmark(urlString: "https://example.com/a", normalizedURLString: "example.com/a")
        link.title = "A link with no preview"
        link.domain = "example.com"

        let snippet = Bookmark(urlString: "", normalizedURLString: "")
        snippet.kind = .text
        snippet.title = "Building in public is fun."
        snippet.snippetBody = "Building in public is fun."
        snippet.isFavorite = true
        return [image, link, snippet]
    }
}

#Preview("List card") {
    let rows = SnippetPreviewData.rows()
    BookmarkListSnippet(
        bookmarks: rows.map { BookmarkAppEntity($0) },
        thumbnails: SnippetThumbnails.forList(rows)
    )
}
#endif
