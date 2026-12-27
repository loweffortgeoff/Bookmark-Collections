import OSLog
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

private let dropLog = Logger(subsystem: "com.loweffortapps.BookmarkCollections", category: "Drop")

struct LibraryGridView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let bookmarks: [Bookmark]
    let collections: [BookmarkCollection]
    let destination: LibraryDestination
    let searchText: String
    let sort: BookmarkSort
    let ascending: Bool
    let onAdd: () -> Void
    let onEdit: (Bookmark) -> Void
    let onInfo: (Bookmark) -> Void
    let onOpen: (Bookmark) -> Void
    let onPermanentDelete: (Bookmark) -> Void
    let onError: (String) -> Void
    let onCommandSelection: (Bookmark) -> Void
    let onDropSummary: (ImportSummary) -> Void
    /// The card to scroll to and highlight, by row identity.
    var focusedBookmarkID: PersistentIdentifier?
    var quickFilter: Binding<LibraryDestination>? = nil
    @AppStorage(LibraryDensity.key) private var density: LibraryDensity = .comfortable

    @AppStorage(LibraryViewMode.storageKey) private var viewMode: LibraryViewMode = .grid
    @State private var isSelecting = false
    @State private var selection: Set<UUID> = []

    private var showsInfo: Bool { !isSelecting && destination != .recentlyDeleted }

    @ViewBuilder
    private func infoButton(_ bookmark: Bookmark) -> some View {
        if showsInfo {
            Button {
                onInfo(bookmark)
            } label: {
                Image(systemName: "info.circle")
                    .font(.body)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(TuckedTheme.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Get Info")
            .accessibilityLabel("Get Info for \(BookmarkAppEntity.displayTitle(for: bookmark))")
            .accessibilityIdentifier("info.open.\(bookmark.id.uuidString)")
        }
    }

    private var visibleBookmarks: [Bookmark] {
        let query = LibraryDestination.searchQuery(searchText)
        return bookmarks
            .filter { destination.matches($0, query: query) }
            .sorted(using: sort.descriptors(ascending: ascending))
    }

    var body: some View {
        // Filtering and sorting walks the whole library, so do it once per
        // body pass rather than once for each place that reads the result.
        let visible = visibleBookmarks
        VStack(spacing: 0) {
            if let quickFilter {
                QuickFilterBar(selection: quickFilter)
            }
            Group {
                if visible.isEmpty {
                    Group {
                        if let quickFilter, destination != .allItems {
                            ContentUnavailableView {
                                Label("No Matching Items", systemImage: "line.3.horizontal.decrease.circle")
                            } actions: {
                                Button("Clear Filter") { quickFilter.wrappedValue = .allItems }
                            }
                        } else if !searchText.isEmpty {
                            ContentUnavailableView.search(text: searchText)
                        } else {
                            emptyState
                        }
                    }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                } else {
                    GeometryReader { proxy in
                        let layout = GridLayout(width: proxy.size.width, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize, density: LibraryDensity.supported ? density : .comfortable)
                        ScrollViewReader { scrollProxy in
                        ScrollView {
                            switch viewMode {
                            case .grid:
                                LazyVGrid(columns: layout.columns, spacing: GridLayout.rowSpacing) {
                                    ForEach(visible, id: \.persistentModelID) { bookmark in
                                        ZStack(alignment: .topTrailing) {
                                            BookmarkCard(
                                                bookmark: bookmark,
                                                showsCollectionBadge: !isViewingCollection,
                                                showsFavoriteBadge: !isSelecting,
                                                liftsOnHover: !isSelecting,
                                                showsInfo: showsInfo,
                                                onOpen: cardOpenAction(for: bookmark),
                                                onCommandSelection: { onCommandSelection(bookmark) }
                                            )
                                            .frame(width: layout.cellWidth)
                                            .overlay {
                                                if focusedBookmarkID == bookmark.persistentModelID {
                                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                        .stroke(Color.accentColor, lineWidth: 3)
                                                        .padding(-4)
                                                        .accessibilityHidden(true)
                                                }
                                            }
                                            if isSelecting {
                                                Image(systemName: selection.contains(bookmark.id) ? "checkmark.circle.fill" : "circle")
                                                    .font(.title2)
                                                    .foregroundStyle(selection.contains(bookmark.id) ? Color.accentColor : Color.secondary)
                                                    .padding(10)
                                                    .accessibilityHidden(true)
                                            }
                                        }
                                        .modifier(itemContextMenu(for: bookmark))
                                        .overlay(alignment: .bottomTrailing) { infoButton(bookmark) }
                                    }
                                }
                                .padding(GridLayout.padding)
                            case .list:
                                LazyVStack(spacing: 0) {
                                    ForEach(visible, id: \.persistentModelID) { bookmark in
                                        BookmarkRow(
                                            bookmark: bookmark,
                                            showsCollection: !isViewingCollection,
                                            isSelecting: isSelecting,
                                            isSelected: selection.contains(bookmark.id),
                                            isFocused: focusedBookmarkID == bookmark.persistentModelID,
                                            showsInfo: showsInfo,
                                            onOpen: cardOpenAction(for: bookmark),
                                            onCommandSelection: { onCommandSelection(bookmark) }
                                        )
                                        .modifier(itemContextMenu(for: bookmark))
                                        .overlay(alignment: .trailing) { infoButton(bookmark) }

                                        if bookmark.persistentModelID != visible.last?.persistentModelID {
                                            Divider()
                                                .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 14 : 82)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .background(
                                    TuckedTheme.cardBackground(colorScheme),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.75)
                                }
                                .padding(GridLayout.padding)
                            }
                        }
                        // ForEach is keyed by persistentModelID, so it doubles as the scroll ID.
                        .onChange(of: focusedBookmarkID, initial: true) { _, id in
                            guard let id else { return }
                            withAnimation { scrollProxy.scrollTo(id, anchor: .center) }
                        }
                        }
                    }
                }
            }
        }
        .background(TuckedTheme.canvasBackground)
        // On the outer stack so an empty library or collection accepts drops too.
        // Links and images (spec §5.3). On macOS, SwiftUI delivers Safari's
        // address-bar drag (a URL plus a `.webloc` file promise) as an item
        // with no types, so that drop falls back to the drag pasteboard.
        .onDrop(of: [.url, .image, .fileURL], isTargeted: nil) { providers in
            guard destination != .recentlyDeleted else { return false }
            for provider in providers {
                dropLog.debug("Drop item types: \(provider.registeredTypeIdentifiers, privacy: .public)")
            }
            // `public.file-url` conforms to `public.url`, so files count here.
            var usable = providers.filter {
                $0.hasItemConformingToTypeIdentifier(UTType.url.identifier)
                    || $0.hasItemConformingToTypeIdentifier(UTType.image.identifier)
            }
            var pasteboardURLs: [URL] = []
            if !usable.contains(where: { $0.hasItemConformingToTypeIdentifier(UTType.url.identifier) }) {
                // No item carries a URL. If the drag still holds a web link
                // (Safari's address bar), it is a link drop: an image-only item
                // there is the site's icon, not a picture to save (rule 2).
                pasteboardURLs = Self.dragPasteboardURLs().filter { !$0.isFileURL || $0.pathExtension == "webloc" }
                if !pasteboardURLs.isEmpty { usable = [] }
            }
            guard !usable.isEmpty || !pasteboardURLs.isEmpty else { return false }
            if !pasteboardURLs.isEmpty {
                dropLog.notice("Drop read \(pasteboardURLs.count, privacy: .public) URL(s) from the drag pasteboard")
            }
            let collection = dropTargetCollection
            // Read now: the drag pasteboard is only valid during the drop.
            let dragFileURLs = Self.dragPasteboardURLs().filter(\.isFileURL)
            Task { @MainActor in
                var drop = await Self.loadDrop(usable)
                Self.nameUntitledImages(&drop, fileURLs: dragFileURLs)
                drop.urls.insert(contentsOf: pasteboardURLs, at: 0)
                let summary = Self.importDrop(drop, into: collection, context: modelContext)
                if summary.stoppedAtLimit || !summary.failedLines.isEmpty {
                    onDropSummary(summary)
                }
            }
            return true
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                selectionBar
            }
        }
        // Selection belongs to the view it was made in. Carried into Recently
        // Deleted, the action bar stayed with no Done button, and bulk Delete
        // there re-stamped the deletion date.
        .onChange(of: isSelecting ? Set(visible.map(\.id)) : []) { _, ids in
            selection.formIntersection(ids)
        }
        .onChange(of: destination) {
            isSelecting = false
            selection.removeAll()
        }
        .toolbar {
            // Done shows whenever selection is on, so there is always a way out.
            if isSelecting || (destination != .recentlyDeleted && !visible.isEmpty) {
                ToolbarItem(placement: .primaryAction) {
                    Button(isSelecting ? "Done" : "Select") {
                        isSelecting.toggle()
                        if !isSelecting { selection.removeAll() }
                    }
                    .accessibilityIdentifier("selection.toggle")
                }
            }
        }
    }

    struct DropContents {
        var urls: [URL] = []
        var images: [ImageImportItem] = []
    }

    /// Sorts a drop's items, each in this order (spec §5.3):
    /// 1. A file is an image when its type is an image. Any other file stays
    ///    on the link path, which reads a Safari `.webloc` and skips the rest
    ///    without a message. Checked first: a file URL is also a URL, and
    ///    not every file drag registers `public.file-url`.
    /// 2. An item with a web URL is a link, even when it also carries an image.
    /// 3. An item with image data only is an image.
    static func loadDrop(_ providers: [NSItemProvider]) async -> DropContents {
        var drop = DropContents()
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                guard let url = await loadURL(from: provider) else { continue }
                guard url.isFileURL else {
                    drop.urls.append(url)
                    continue
                }
                // The file's own type decides. A registered image flavor can
                // be a PDF's preview or icon, so it only supplies the bytes.
                guard UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true else {
                    drop.urls.append(url)
                    continue
                }
                // The file first. The provider's flavor of the file's own type
                // is the fallback, for a file the app cannot read directly.
                var data = readFile(url)
                if data == nil,
                   let fileType = UTType(filenameExtension: url.pathExtension),
                   provider.hasItemConformingToTypeIdentifier(fileType.identifier) {
                    data = await loadData(from: provider, type: fileType.identifier)
                }
                drop.images.append(ImageImportItem(
                    data: data,
                    title: url.deletingPathExtension().lastPathComponent,
                    label: url.lastPathComponent
                ))
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                drop.images.append(ImageImportItem(
                    data: await loadData(from: provider, type: UTType.image.identifier),
                    title: provider.suggestedName,
                    label: provider.suggestedName ?? "Dropped image"
                ))
            }
        }
        return drop
    }

    /// Names untitled images from the drag's image file URLs, in order. A
    /// Finder file drag arrives as one image item with no name, while the
    /// file URLs ride on the drag pasteboard (macOS 27.2, 2026-12-11). Files
    /// already used as a title are skipped. When the counts differ, a name
    /// cannot be matched to its picture, so the fallback title stays.
    static func nameUntitledImages(_ drop: inout DropContents, fileURLs: [URL]) {
        let titles = Set(drop.images.compactMap(\.title))
        let files = fileURLs.filter {
            $0.isFileURL
                && UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true
                && !titles.contains($0.deletingPathExtension().lastPathComponent)
        }
        let untitled = drop.images.indices.filter { drop.images[$0].title == nil }
        guard !untitled.isEmpty, untitled.count == files.count else { return }
        for (index, file) in zip(untitled, files) {
            drop.images[index] = ImageImportItem(
                data: drop.images[index].data,
                title: file.deletingPathExtension().lastPathComponent,
                label: file.lastPathComponent
            )
        }
    }

    /// Links first, then images. At the free limit the rest are not tried and
    /// what was saved stays (F22).
    static func importDrop(
        _ drop: DropContents,
        into collection: BookmarkCollection?,
        context: ModelContext
    ) -> ImportSummary {
        var summary = LibraryImportService(context: context)
            .importDroppedURLs(drop.urls, collection: collection)
        summary.imageCount = drop.images.count
        guard !summary.stoppedAtLimit, !drop.images.isEmpty else { return summary }
        let images = ImageImportService(context: context).importItems(drop.images, into: collection)
        summary.newCount += images.newCount
        summary.failedLines += images.failedLines
        summary.stoppedAtLimit = images.stoppedAtLimit
        return summary
    }

    /// The item's URL. Read as an object first: on iOS an `NSURL` item's
    /// data is an archived plist, not the URL's bytes. The bytes stay the
    /// fallback, as the link drop has always read them.
    private static func loadURL(from provider: NSItemProvider) async -> URL? {
        if provider.canLoadObject(ofClass: URL.self) {
            let url: URL? = await withCheckedContinuation { continuation in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    continuation.resume(returning: url)
                }
            }
            if let url { return url }
        }
        let type = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) ? UTType.fileURL : .url
        return await loadData(from: provider, type: type.identifier).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
    }

    private static func loadData(from provider: NSItemProvider, type: String) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    private static func readFile(_ url: URL) -> Data? {
        let needsScope = url.startAccessingSecurityScopedResource()
        defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
        return try? Data(contentsOf: url)
    }

    /// The URLs on the system drag pasteboard (macOS only; empty on iOS).
    private static func dragPasteboardURLs() -> [URL] {
        #if os(macOS)
        let objects = NSPasteboard(name: .drag).readObjects(forClasses: [NSURL.self], options: nil)
        return (objects as? [URL]) ?? []
        #else
        return []
        #endif
    }

    /// New links dropped while a collection is open join that collection.
    private var dropTargetCollection: BookmarkCollection? {
        guard case let .collection(id) = destination else { return nil }
        return collections.first(where: { $0.id == id })
    }

    private var isViewingCollection: Bool {
        if case .collection = destination { return true }
        return false
    }

    private var selectedBookmarks: [Bookmark] {
        visibleBookmarks.filter { selection.contains($0.id) }
    }

    private var selectionBar: some View {
        // Bulk Share sends web addresses only. With none in the selection
        // the share sheet would open empty, so the control is disabled.
        let shareURLs = selectedBookmarks.compactMap { URL(string: $0.urlString) }
        return LazyVGrid(
            columns: Array(
                repeating: GridItem(.flexible(minimum: 44), spacing: 0),
                count: dynamicTypeSize.isAccessibilitySize ? 3 : 5
            ),
            spacing: 12
        ) {
            Button("Favorite", systemImage: "star") {
                updateSelection { $0.isFavorite = true }
            }
            .accessibilityIdentifier("selection.favorite")
            Button("Unfavorite", systemImage: "star.slash") {
                updateSelection { $0.isFavorite = false }
            }
            Menu {
                Button("Unfiled") { moveSelection(to: nil) }
                ForEach(collections, id: \.persistentModelID) { collection in
                    Button(collection.name) { moveSelection(to: collection) }
                }
            } label: {
                Label("Move", systemImage: "folder")
            }
            ShareLink(items: shareURLs) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .disabled(shareURLs.isEmpty)
            Button("Delete", systemImage: "trash", role: .destructive) {
                let now = Date()
                updateSelection {
                    $0.deletedAt = now
                    $0.modifiedAt = now
                }
            }
            .accessibilityIdentifier("selection.delete")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .disabled(selection.isEmpty)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        // Without a backing the icons sat on whatever card scrolled under them.
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func toggleSelection(_ bookmark: Bookmark) {
        if !selection.insert(bookmark.id).inserted {
            selection.remove(bookmark.id)
        }
    }

    private func itemContextMenu(for bookmark: Bookmark) -> BookmarkItemContextMenu {
        BookmarkItemContextMenu(
            bookmark: bookmark,
            isRecentlyDeleted: destination == .recentlyDeleted,
            onEdit: { onEdit(bookmark) },
            onInfo: { onInfo(bookmark) },
            onPermanentDelete: { onPermanentDelete(bookmark) },
            onError: onError
        )
    }

    private func cardOpenAction(for bookmark: Bookmark) -> (() -> Void)? {
        if isSelecting { return { toggleSelection(bookmark) } }
        return { onOpen(bookmark) }
    }

    private func moveSelection(to collection: BookmarkCollection?) {
        updateSelection { $0.collection = collection }
    }

    private func updateSelection(_ update: (Bookmark) -> Void) {
        let now = Date()
        for bookmark in selectedBookmarks {
            update(bookmark)
            bookmark.modifiedAt = now
        }
        do {
            try modelContext.save()
            selection.removeAll()
            isSelecting = false
        } catch {
            onError(error.localizedDescription)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 16) {
            switch destination {
            case .recentlyDeleted:
                ContentUnavailableView(
                    "Recently Deleted Is Empty",
                    systemImage: "trash",
                    description: Text("Deleted bookmarks remain recoverable here for 30 days.")
                )
            case .favorites:
                ContentUnavailableView(
                    "No Favorites",
                    systemImage: "star",
                    description: Text("Favorite a bookmark to find it here.")
                )
            case .collection:
                ContentUnavailableView(
                    "No Bookmarks",
                    systemImage: "folder",
                    description: Text("Move bookmarks into this collection from their Edit menu.")
                )
            case .images:
                ContentUnavailableView(
                    "No Images",
                    systemImage: "photo",
                    description: Text("Share a screenshot or image from another app to save it here.")
                )
            case .links:
                ContentUnavailableView(
                    "No Links",
                    systemImage: "link",
                    description: Text("Share a link from another app or add one here.")
                )
            case .snippets:
                ContentUnavailableView(
                    "No Snippets",
                    systemImage: "text.quote",
                    description: Text("Save a piece of text to find it here.")
                )
            case .allItems:
                ContentUnavailableView(
                    "No Bookmarks",
                    systemImage: "bookmark",
                    description: Text("Share a link from another app or add one here.")
                )
                Button("Add Link", action: onAdd)
                    .buttonStyle(.borderedProminent)
            case .forgotten:
                ContentUnavailableView(
                    "Nothing forgotten yet",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Items you’ve never opened that are older than 30 days show up here.")
                )
            }
        }
        .padding()
    }
}

/// Shared context menu attached to both `BookmarkCard` and `BookmarkRow`.
private struct BookmarkItemContextMenu: ViewModifier {
    let bookmark: Bookmark
    let isRecentlyDeleted: Bool
    let onEdit: () -> Void
    let onInfo: () -> Void
    let onPermanentDelete: () -> Void
    let onError: (String) -> Void

    func body(content: Content) -> some View {
        content.contextMenu {
            BookmarkActions(
                bookmark: bookmark,
                isRecentlyDeleted: isRecentlyDeleted,
                onEdit: onEdit,
                onInfo: onInfo,
                onPermanentDelete: onPermanentDelete,
                onError: onError
            )
        }
    }
}

/// Column count and cell width derived from the grid's available width.
///
/// iPadOS windowed resize doesn't reliably re-propose width to
/// already-materialized LazyVGrid cells, leaving stale/clipped geometry
/// ("window shade" effect). Fixed columns plus an explicit card frame make
/// width an input every cell re-renders with, so cells resize in place
/// instead of the grid being torn down and rebuilt as the width changes.
struct GridLayout {
    #if os(macOS)
    static let padding: CGFloat = 24
    static let spacing: CGFloat = 20
    static let rowSpacing: CGFloat = 20
    #else
    static let padding: CGFloat = 16
    static let spacing: CGFloat = 14
    static let rowSpacing: CGFloat = 18
    #endif

    let columns: [GridItem]
    let cellWidth: CGFloat

    init(width: CGFloat, isAccessibilitySize: Bool, density: LibraryDensity = .comfortable) {
        let available = max(width - Self.padding * 2, 1)
        if isAccessibilitySize {
            cellWidth = available
            columns = [GridItem(.fixed(available))]
            return
        }
        let count = max(1, Int((available + Self.spacing) / (density.widths.lowerBound + Self.spacing)))
        let fitted = (available - Self.spacing * CGFloat(count - 1)) / CGFloat(count)
        // Rounded down to whole points so neighbouring widths don't re-render
        // every cell for sub-point changes during a resize drag.
        cellWidth = min(density.widths.upperBound, fitted.rounded(.down))
        columns = Array(repeating: GridItem(.fixed(cellWidth), spacing: Self.spacing), count: count)
    }
}
