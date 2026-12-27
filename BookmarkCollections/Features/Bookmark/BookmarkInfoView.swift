import SwiftData
import SwiftUI

struct BookmarkInfoView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingImage = false
    @State private var expanded = false
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query(sort: \BookmarkCollection.sortPosition) private var collections: [BookmarkCollection]

    let bookmark: Bookmark
    var onSaveLink: (String) -> Void = { _ in }
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                        .listRowInsets(EdgeInsets())
                    VStack(alignment: .leading, spacing: 10) {
                        let heading = BookmarkInfoHeading(bookmark)
                        Text(verbatim: heading.title)
                            .font(heading.title.count > 90 ? .body.weight(.medium) : .title2.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let summary = heading.summary {
                            Text(verbatim: summary)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        if !bookmark.urlString.isEmpty && bookmark.kind != .image {
                            Text(bookmark.urlString)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .textSelection(.enabled)
                        }
                        actions
                            .labelStyle(.titleOnly)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 6)
                }
                Section("Organization") {
                    CollectionChipPicker(collections: collections, selection: collectionSelection)
                    // Not LabeledContent: on iOS it merges the row label into
                    // the button, and VoiceOver reads "Favorite, Favorite".
                    HStack {
                        Text("Favorite")
                            .accessibilityHidden(true)
                        Spacer()
                        FavoriteStarButton(isFavorite: favoriteSelection)
                    }
                }
                if bookmark.kind == .image, let recognizedText = bookmark.recognizedText {
                    ImageTextSection(text: recognizedText, onSaveLink: onSaveLink)
                }
                Section("Details") {
                    if let opened = bookmark.lastOpenedAt {
                        LabeledContent("Last Opened", value: opened.formatted(date: .abbreviated, time: .shortened))
                    }
                    LabeledContent("Added", value: bookmark.createdAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Modified", value: bookmark.modifiedAt.formatted(date: .abbreviated, time: .shortened))
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Get Info")
            .toolbarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingImage) { ImageViewerView(bookmark: bookmark) }
            .accessibilityIdentifier("bookmarkInfo")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 460, minHeight: 520, idealHeight: 630)
        #endif
    }

    private var collectionSelection: Binding<UUID?> {
        Binding(
            get: { bookmark.collection?.id },
            set: { id in
                perform {
                    try BookmarkRepository(context: modelContext)
                        .move(bookmark, to: collections.first(where: { $0.id == id }))
                }
            }
        )
    }

    private var favoriteSelection: Binding<Bool> {
        Binding(
            get: { bookmark.isFavorite },
            set: { favorite in
                perform {
                    try BookmarkRepository(context: modelContext).setFavorite(bookmark, to: favorite)
                }
            }
        )
    }

    @ViewBuilder
    private var preview: some View {
        if bookmark.kind == .text {
            let excerpt = bookmark.snippetBody.prefix(160).split(
                maxSplits: 5, omittingEmptySubsequences: false, whereSeparator: \.isNewline
            ).prefix(5).joined(separator: "\n")
            let canExpand = excerpt != bookmark.snippetBody
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "quote.opening").foregroundStyle(.secondary).accessibilityHidden(true)
                Text(verbatim: canExpand && !expanded ? excerpt + "…" : bookmark.snippetBody)
                    .font(.system(.body, design: .serif))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if canExpand {
                    Button(expanded ? "Show Less" : "Show More") { expanded.toggle() }
                        .buttonStyle(.borderless)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TuckedTheme.Surface.fujiMorning.gradient(scheme, contrast: contrast))
        } else {
            Color.clear
                .frame(height: 180)
                .overlay {
                    PreviewThumbnail(bookmark: bookmark) {
                        if bookmark.kind == .link {
                            BookmarkFallbackPreview(bookmark: bookmark)
                        } else {
                            Label("Image Unavailable", systemImage: "photo")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .clipped()
                .accessibilityHidden(bookmark.kind == .link)
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch bookmark.kind {
        case .image:
            Button("View Image", systemImage: "photo") {
                perform {
                    try BookmarkRepository(context: modelContext).markOpened(bookmark)
                    showingImage = true
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(bookmark.previewImageData == nil)
        case .text:
            copyButton(bookmark.snippetBody, title: "Copy Text")
                .buttonStyle(.borderedProminent)
        case .link:
            if typeSize >= .xxLarge {
                VStack(alignment: .leading) { linkActions }
            } else {
                HStack { linkActions }
            }
        }
    }

    @ViewBuilder
    private var linkActions: some View {
        Button("Open Link", systemImage: "arrow.up.right.square") {
            guard let url = URL(string: bookmark.urlString) else { return }
            perform {
                try BookmarkRepository(context: modelContext).markOpened(bookmark)
                openURL(url)
            }
        }
        .buttonStyle(.borderedProminent)
        copyButton(bookmark.urlString, title: "Copy URL")
            .buttonStyle(.bordered)
    }

    private func copyButton(_ value: String, title: LocalizedStringKey) -> some View {
        Button(copied ? "Copied" : title, systemImage: copied ? "checkmark" : "doc.on.doc") {
            SnippetPasteboard.copy(value)
            copied = true
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = false }
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Only separate a GitHub repository description when the URL confirms the
/// exact owner/repository prefix. Colons in ordinary titles remain literal.
struct BookmarkInfoHeading {
    let title: String
    let summary: String?

    @MainActor
    init(_ bookmark: Bookmark) {
        let saved = BookmarkAppEntity.displayTitle(for: bookmark)
        if bookmark.kind == .link,
           let url = URL(string: bookmark.urlString),
           url.host?.lowercased() == "github.com",
           url.pathComponents.count == 3,
           let separator = saved.range(of: ": "),
           saved[..<separator.lowerBound].lowercased() == url.pathComponents.dropFirst().joined(separator: "/").lowercased() {
            title = String(saved[..<separator.lowerBound])
            summary = String(saved[separator.upperBound...])
        } else {
            title = saved
            summary = nil
        }
    }
}
