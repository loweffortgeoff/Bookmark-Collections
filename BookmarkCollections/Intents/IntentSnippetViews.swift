import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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

/// One bookmark, shown inside Siri and Shortcuts after an intent runs.
struct BookmarkCardSnippet: View {
    let bookmark: BookmarkAppEntity

    var body: some View {
        BookmarkSnippetRow(bookmark: bookmark, showsExcerpt: true)
            .padding()
            .modifier(SystemAppearance())
    }
}

/// The first five bookmarks of a result, then "+N more".
struct BookmarkListSnippet: View {
    static let visibleCount = 5

    let bookmarks: [BookmarkAppEntity]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(bookmarks.prefix(Self.visibleCount), id: \.id) { bookmark in
                BookmarkSnippetRow(bookmark: bookmark, showsExcerpt: false)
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
    let showsExcerpt: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: bookmark.kind.systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)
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

    /// Domain and collection, when present.
    private var detail: String? {
        let parts = [bookmark.domain, bookmark.collection?.name ?? ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
