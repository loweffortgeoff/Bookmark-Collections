import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct BookmarkCard: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool
    @State private var isHovered = false
    let bookmark: Bookmark
    let showsCollectionBadge: Bool
    let showsFavoriteBadge: Bool
    let liftsOnHover: Bool
    let showsInfo: Bool
    let onOpen: (() -> Void)?
    let onCommandSelection: (() -> Void)?

    private static let cornerRadius: CGFloat = 16

    init(
        bookmark: Bookmark,
        showsCollectionBadge: Bool = true,
        showsFavoriteBadge: Bool = true,
        liftsOnHover: Bool = true,
        showsInfo: Bool = false,
        onOpen: (() -> Void)? = nil,
        onCommandSelection: (() -> Void)? = nil
    ) {
        self.bookmark = bookmark
        self.showsCollectionBadge = showsCollectionBadge
        self.showsFavoriteBadge = showsFavoriteBadge
        self.liftsOnHover = liftsOnHover
        self.showsInfo = showsInfo
        self.onOpen = onOpen
        self.onCommandSelection = onCommandSelection
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        // Visual only: hover never sets the command target (DECISIONS 2026-10-24).
        let isLifted = liftsOnHover && isHovered
        Button {
            onCommandSelection?()
            if let onOpen {
                onOpen()
            } else if let url = URL(string: bookmark.urlString) {
                openURL(url)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Fixed 16:9 canvas; the preview draws in an overlay so an
                // overflowing scaledToFill image can never stretch the card.
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { preview }
                    .overlay(alignment: .topLeading) {
                        if showsCollectionBadge,
                           bookmark.kind != .text,
                           let collectionName = bookmark.collection?.name,
                           !collectionName.isEmpty {
                            collectionOverlayBadge(collectionName)
                                .padding(8)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if showsFavoriteBadge && bookmark.isFavorite {
                            favoriteBadge
                                .padding(8)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06))
                            .frame(height: 0.5)
                    }
                    .clipped()

                VStack(alignment: .leading, spacing: 6) {
                    Text(displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        // Reserving a second line keeps grid rows even; the
                        // accessibility layout is one column, so it only adds a gap.
                        .lineLimit(2, reservesSpace: !dynamicTypeSize.isAccessibilitySize)

                    metadataRow
                        .padding(.trailing, showsInfo ? 32 : 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .background(TuckedTheme.cardBackground(colorScheme))
            .clipShape(shape)
            .overlay {
                shape
                    .strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.75)
            }
            // Scoped so only the lift animates, not badges that change in the same update.
            .animation(.spring(duration: 0.2, bounce: 0)) {
                $0
                    .shadow(
                        color: isLifted ? TuckedTheme.cardHoverShadow(colorScheme) : TuckedTheme.cardShadow(colorScheme),
                        radius: isLifted ? 14 : 8,
                        y: isLifted ? 6 : 3
                    )
                    .scaleEffect(isLifted && !reduceMotion ? 1.02 : 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onCommandSelection?() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(displayTitle)
        .accessibilityValue(accessibilityValue)
        .accessibilityIdentifier(cardIdentifier)
    }

    private func collectionOverlayBadge(_ name: String) -> some View {
        Text(name)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.45), lineWidth: 0.5)
            }
            .frame(maxWidth: 112, alignment: .leading)
            .accessibilityHidden(true)
    }

    private var favoriteBadge: some View {
        Image(systemName: "star.fill")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(TuckedTheme.favoriteGold(colorScheme))
            .frame(width: 22, height: 22)
            .background(.ultraThinMaterial, in: Circle())
            .overlay {
                Circle()
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.45), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }

    private var metadataRow: some View {
        HStack(spacing: 5) {
            sourceIcon
                .frame(width: 14, height: 14)
                .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                .accessibilityHidden(true)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if showsCollectionBadge,
               bookmark.kind == .text,
               let collectionName = bookmark.collection?.name,
               !collectionName.isEmpty {
                Spacer(minLength: 4)
                Text(collectionName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(TuckedTheme.accent)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        TuckedTheme.accent.opacity(colorScheme == .dark ? 0.20 : 0.11),
                        in: Capsule()
                    )
                    .layoutPriority(-1)
            }
        }
    }

    @ViewBuilder
    private var sourceIcon: some View {
        switch bookmark.kind {
        case .link:
            FaviconThumbnail(bookmark: bookmark) {
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        case .image:
            Image(systemName: "photo")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
        case .text:
            Image(systemName: "text.quote")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(TuckedTheme.accent.opacity(0.75))
        }
    }

    @ViewBuilder
    private var preview: some View {
        if bookmark.kind == .text {
            SnippetExcerpt(text: bookmark.snippetBody)
        } else {
            PreviewThumbnail(bookmark: bookmark) {
                BookmarkFallbackPreview(bookmark: bookmark)
            }
            .accessibilityHidden(true)
        }
    }

    private var subtitle: String {
        switch bookmark.kind {
        case .text:
            bookmark.domain.isEmpty ? "Snippet" : bookmark.domain
        case .image:
            bookmark.createdAt.formatted(date: .abbreviated, time: .omitted)
        case .link:
            bookmark.domain
        }
    }

    private var displayTitle: String {
        bookmark.title.isEmpty ? (bookmark.domain.isEmpty ? bookmark.urlString : bookmark.domain) : bookmark.title
    }

    private var accessibilityValue: String {
        [
            bookmark.domain,
            snippetAccessibilityExcerpt,
            bookmark.collection?.name,
            bookmark.isFavorite ? "Favorite" : nil
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    /// `SnippetExcerpt` is `accessibilityHidden` so the card reads as one
    /// element — a snippet's body has to surface here instead, bounded so
    /// VoiceOver doesn't announce an unbounded wall of text.
    private var snippetAccessibilityExcerpt: String? {
        guard bookmark.kind == .text else { return nil }
        let trimmed = bookmark.snippetBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.count > 200 ? "\(trimmed.prefix(200))…" : trimmed
    }

    private var cardIdentifier: String {
        let component = URL(string: bookmark.urlString)?.lastPathComponent
        return "bookmark.\(component?.isEmpty == false ? component! : bookmark.id.uuidString)"
    }
}

struct BookmarkFallbackPreview: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme
    let bookmark: Bookmark

    var body: some View {
        ZStack {
            TuckedTheme.Surface.link(bookmark.domain.isEmpty ? bookmark.title : bookmark.domain)
                .gradient(colorScheme, contrast: contrast)

            FaviconThumbnail(bookmark: bookmark) {
                Text(String((bookmark.domain.first ?? "?")).uppercased())
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(TuckedTheme.accent)
            }
            .frame(width: 26, height: 26)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .frame(width: 44, height: 44)
            .background(
                TuckedTheme.cardBackground(colorScheme),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.5)
            }
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 6, y: 2)
        }
    }
}
