import SwiftUI

/// Compact horizontal list row for `LibraryViewMode.list` (spec §7, visual refresh §3.1).
struct BookmarkRow: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @FocusState private var isKeyboardFocused: Bool
    @State private var isHovered = false

    let bookmark: Bookmark
    let showsCollection: Bool
    let isSelecting: Bool
    let isSelected: Bool
    let isFocused: Bool
    let showsInfo: Bool
    let onOpen: (() -> Void)?
    let onCommandSelection: (() -> Void)?

    private static let thumbnailCornerRadius: CGFloat = 10

    init(
        bookmark: Bookmark,
        showsCollection: Bool = true,
        isSelecting: Bool = false,
        isSelected: Bool = false,
        isFocused: Bool = false,
        showsInfo: Bool = false,
        onOpen: (() -> Void)? = nil,
        onCommandSelection: (() -> Void)? = nil
    ) {
        self.bookmark = bookmark
        self.showsCollection = showsCollection
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.showsInfo = showsInfo
        self.onOpen = onOpen
        self.onCommandSelection = onCommandSelection
    }

    var body: some View {
        Button {
            onCommandSelection?()
            if let onOpen {
                onOpen()
            } else if let url = URL(string: bookmark.urlString) {
                openURL(url)
            }
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    accessibilityLayout
                } else {
                    standardLayout
                }
            }
            .padding(.trailing, showsInfo ? 36 : 0)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(rowBackground)
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.accentColor, lineWidth: 2.5)
                        .padding(2)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Visual only: hover never sets the command target (DECISIONS 2026-10-24).
        .onHover { isHovered = $0 }
        .focused($isKeyboardFocused)
        .onChange(of: isKeyboardFocused) { _, focused in
            if focused { onCommandSelection?() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(displayTitle)
        .accessibilityValue(accessibilityValue)
        .accessibilityIdentifier(rowIdentifier)
    }

    private var standardLayout: some View {
        HStack(spacing: 12) {
            if isSelecting {
                selectionIndicator
            }

            thumbnail(size: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if bookmark.kind == .text, let excerpt = snippetPreview {
                    Text(excerpt)
                        .font(.system(.caption, design: .serif))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                metadataRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailingAccessories
        }
    }

    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if isSelecting {
                    selectionIndicator
                }
                thumbnail(size: 48)
                Spacer(minLength: 4)
                if bookmark.isFavorite && !isSelecting {
                    favoriteStar
                }
            }

            Text(displayTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(3)

            if bookmark.kind == .text, let excerpt = snippetPreview {
                Text(excerpt)
                    .font(.system(.caption, design: .serif))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            metadataRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isSelecting && isSelected {
            TuckedTheme.accent.opacity(colorScheme == .dark ? 0.16 : 0.08)
        } else if isHovered && !isSelecting {
            Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.035)
        } else {
            Color.clear
        }
    }

    private var selectionIndicator: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            .accessibilityHidden(true)
    }

    private func thumbnail(size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.thumbnailCornerRadius, style: .continuous)
        return Color.clear
            .frame(width: size, height: size)
            .overlay { thumbnailContent }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.75)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var thumbnailContent: some View {
        if bookmark.kind == .text {
            ZStack {
                TuckedTheme.Surface.fujiMorning.gradient(colorScheme, contrast: contrast)
                Image(systemName: "quote.opening")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TuckedTheme.accent.opacity(colorScheme == .dark ? 0.85 : 0.70))
            }
        } else {
            PreviewThumbnail(bookmark: bookmark) {
                fallbackThumbnail
            }
        }
    }

    private var fallbackThumbnail: some View {
        ZStack {
            TuckedTheme.Surface.link(bookmark.domain.isEmpty ? bookmark.title : bookmark.domain)
                .gradient(colorScheme, contrast: contrast)

            FaviconThumbnail(bookmark: bookmark) {
                Text(siteInitial)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(TuckedTheme.accent)
            }
            .frame(width: 22, height: 22)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .frame(width: 32, height: 32)
            .background(
                TuckedTheme.cardBackground(colorScheme),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.5)
            }
        }
    }

    @ViewBuilder
    private var metadataRow: some View {
        let collectionName = showsCollection ? bookmark.collection?.name : nil
        let hasCollection = collectionName.map { !$0.isEmpty } ?? false
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    sourceIcon
                        .frame(width: 14, height: 14)
                        .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                        .accessibilityHidden(true)
                    Text(resolvedSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                if hasCollection, let collectionName {
                    collectionPill(collectionName)
                }
            }
        } else {
            HStack(spacing: 6) {
                sourceIcon
                    .frame(width: 14, height: 14)
                    .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                    .accessibilityHidden(true)

                Text(resolvedSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if hasCollection, let collectionName {
                    collectionPill(collectionName)
                        .layoutPriority(-1)
                }
            }
        }
    }

    private func collectionPill(_ name: String) -> some View {
        Text(name)
            .font(.caption2.weight(.medium))
            .foregroundStyle(TuckedTheme.accent)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                TuckedTheme.accent.opacity(colorScheme == .dark ? 0.20 : 0.11),
                in: Capsule()
            )
    }

    @ViewBuilder
    private var trailingAccessories: some View {
        let showStar = bookmark.isFavorite && !isSelecting
        let showDate = showsTrailingDate
        if showStar || showDate {
            HStack(spacing: 8) {
                if showStar {
                    favoriteStar
                }
                if showDate {
                    Text(bookmark.createdAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
    }

    private var favoriteStar: some View {
        Image(systemName: "star.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(TuckedTheme.favoriteGold(colorScheme))
            .accessibilityHidden(true)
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

    private var showsTrailingDate: Bool {
        guard !dynamicTypeSize.isAccessibilitySize else { return false }
        #if os(macOS)
        return true
        #else
        return horizontalSizeClass == .regular
        #endif
    }

    private var resolvedSubtitle: String {
        Self.subtitle(for: bookmark, showsTrailingDate: showsTrailingDate)
    }

    /// Metadata line text for a list row. For an image whose title is the
    /// derived date fallback, surfaces the first non-empty line of recognized
    /// OCR text when available (spec §7).
    static func subtitle(for bookmark: Bookmark, showsTrailingDate: Bool = false) -> String {
        switch bookmark.kind {
        case .text:
            return bookmark.domain.isEmpty ? "Snippet" : bookmark.domain
        case .image:
            if isDerivedImageTitle(bookmark.title),
               let line = firstNonEmptyLine(of: bookmark.recognizedText) {
                return line
            }
            if showsTrailingDate {
                return "Image"
            }
            return bookmark.createdAt.formatted(date: .abbreviated, time: .omitted)
        case .link:
            return bookmark.domain
        }
    }

    static func isDerivedImageTitle(_ title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.hasPrefix("Image — ")
    }

    static func firstNonEmptyLine(of text: String?) -> String? {
        guard let text else { return nil }
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return nil
    }

    private var displayTitle: String {
        bookmark.title.isEmpty ? (bookmark.domain.isEmpty ? bookmark.urlString : bookmark.domain) : bookmark.title
    }

    private var siteInitial: String {
        String((bookmark.domain.first ?? "?")).uppercased()
    }

    private var snippetPreview: String? {
        let trimmed = bookmark.snippetBody.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private var accessibilityValue: String {
        [
            bookmark.domain.isEmpty ? nil : bookmark.domain,
            snippetAccessibilityExcerpt,
            bookmark.collection?.name,
            bookmark.isFavorite ? "Favorite" : nil,
            isSelecting && isSelected ? "Selected" : nil
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    private var snippetAccessibilityExcerpt: String? {
        guard bookmark.kind == .text else { return nil }
        let trimmed = bookmark.snippetBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.count > 200 ? "\(trimmed.prefix(200))…" : trimmed
    }

    private var rowIdentifier: String {
        let component = URL(string: bookmark.urlString)?.lastPathComponent
        return "bookmarkRow.\(component?.isEmpty == false ? component! : bookmark.id.uuidString)"
    }
}
