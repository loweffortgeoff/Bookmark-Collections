import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LibraryRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query(sort: [SortDescriptor(\Bookmark.createdAt), SortDescriptor(\Bookmark.id)])
    private var bookmarks: [Bookmark]
    @Query(sort: [SortDescriptor(\BookmarkCollection.sortPosition), SortDescriptor(\BookmarkCollection.id)])
    private var collections: [BookmarkCollection]

    @State private var destination: LibraryDestination? = .allItems
    @State private var searchText = ""
    @State private var isSearchPresented = false
    @State private var sort: BookmarkSort = .dateAdded
    @State private var ascending = false
    @State private var sheet: SheetDestination?
    @State private var permanentlyDeleting: Bookmark?
    @State private var emptyingRecentlyDeleted = false
    @State private var deletingCollection: BookmarkCollection?
    @State private var errorMessage: String?
    @State private var commandBookmark: Bookmark?
    @State private var focusedBookmarkID: PersistentIdentifier?
    @Environment(MenuBarRouter.self) private var menuBarRouter
    #if os(macOS)
    @State private var isAddingImages = false
    #else
    @Environment(\.scenePhase) private var scenePhase
    @State private var pendingClipboardSave = false
    #endif

    var body: some View {
        let pendingRequest = oldestPendingRequest
        navigationView
            .sheet(item: $sheet, content: sheetContent)
            .alert("Delete Permanently?", isPresented: permanentDeletePresented, presenting: permanentlyDeleting) { bookmark in
                Button("Delete Permanently", role: .destructive) {
                    perform {
                        try BookmarkRepository(context: modelContext).permanentlyDelete(bookmark)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { bookmark in
                Text("“\(bookmark.title.isEmpty ? bookmark.domain : bookmark.title)” cannot be recovered.")
            }
            .alert("Empty Recently Deleted?", isPresented: $emptyingRecentlyDeleted) {
                Button("Delete Permanently", role: .destructive) {
                    perform {
                        for bookmark in bookmarks where bookmark.deletedAt != nil {
                            modelContext.delete(bookmark)
                        }
                        try modelContext.save()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All recently deleted bookmarks will be permanently removed.")
            }
            .alert("Delete Collection?", isPresented: collectionDeletePresented, presenting: deletingCollection) { collection in
                Button("Delete Collection", role: .destructive) {
                    perform {
                        try CollectionRepository(context: modelContext).delete(collection)
                        if destination == .collection(collection.id) {
                            destination = .allItems
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { collection in
                Text("Bookmarks in “\(collection.name)” will remain in All Items.")
            }
            .alert("Couldn’t Complete Action", isPresented: errorPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Try again.")
            }
            .focusedSceneValue(\.bookmarkCommandActions, commandActions)
            .task(id: pendingRequest) {
                guard !ProcessInfo.processInfo.arguments.contains("-ui-testing"),
                      let pendingRequest else { return }
                try? await MetadataEnricher(
                    context: modelContext,
                    provider: LinkPresentationMetadataProvider()
                ).enrichPendingBookmark(id: pendingRequest.id)
            }
            .onAppear(perform: consumeMenuBarRequest)
            .onChange(of: menuBarRouter.generation) { consumeMenuBarRequest() }
            .onChange(of: sheet?.blocksAppActions == true, initial: true) { _, blocked in
                menuBarRouter.isBlocked = blocked
            }
            #if os(iOS)
            .onChange(of: scenePhase) { openPendingClipboardSave() }
            #endif
            .onChange(of: visibleCommandBookmark?.id) { _, bookmarkID in
                if bookmarkID == nil { commandBookmark = nil }
            }
            #if os(macOS)
            .fileImporter(
                isPresented: $isAddingImages,
                allowedContentTypes: [.image],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case let .success(urls):
                    perform {
                        let summary = try ImageImportService(context: modelContext).importImages(at: urls)
                        if summary.stoppedAtLimit {
                            sheet = .paywall
                        } else if !summary.failedLines.isEmpty {
                            errorMessage = "Could not add \(summary.failedLines.count) of \(urls.count) images."
                        }
                    }
                case let .failure(error):
                    errorMessage = error.localizedDescription
                }
            }
            #endif
    }

    private func consumeMenuBarRequest() {
        // A menu bar or Quick Action request must not close an editor with
        // unsaved text, the paywall, or a drop summary. It is dropped, not
        // kept: a kept request would fire later, when the user no longer
        // expects it. The window still comes forward.
        guard let request = menuBarRouter.consume(blocked: sheet?.blocksAppActions == true) else { return }
        sheet = nil
        switch request {
        case let .destination(target):
            destination = target
            searchText = ""
        case .search:
            destination = .allItems
            isSearchPresented = true
        case .settings:
            sheet = .settings
        case let .addLink(url):
            sheet = .addBookmark(initialURL: url ?? "")
        case .newSnippet:
            sheet = .snippetEditor(nil)
        case .saveFromClipboard:
            #if os(macOS)
            Task {
                let url = await ClipboardURLAssist.currentClipboardURL()
                if sheet?.blocksAppActions != true {
                    sheet = .addBookmark(initialURL: url ?? "")
                }
            }
            #else
            // A Quick Action arrives before the scene is active, and iOS
            // returns no clipboard to an inactive app. Read once active.
            pendingClipboardSave = true
            openPendingClipboardSave()
            #endif
        case let .focusBookmark(id):
            focusBookmark(id: id)
        case let .showBookmark(id):
            // The intent already marked it opened.
            guard let bookmark = focusBookmark(id: id) else { return }
            switch bookmark.kind {
            case .image: sheet = .imageViewer(bookmark)
            case .text: sheet = .snippetEditor(bookmark)
            case .link: break
            }
        }
    }

    #if os(iOS)
    private func openPendingClipboardSave() {
        guard pendingClipboardSave, scenePhase == .active else { return }
        pendingClipboardSave = false
        guard sheet?.blocksAppActions != true else { return }
        // Explicit action: the system paste prompt is expected here.
        sheet = .addBookmark(initialURL: ClipboardURLAssist.readClipboardURLForExplicitAction() ?? "")
    }
    #endif

    private var navigationView: some View {
        NavigationSplitView {
            CollectionListView(
                selection: $destination,
                onCreate: { sheet = .newCollection },
                onEdit: { sheet = .editCollection($0) },
                onDelete: { deletingCollection = $0 },
                onSettings: { sheet = .settings }
            )
            .navigationTitle("Bookmarks")
        } detail: {
            LibraryGridView(
                bookmarks: bookmarks,
                collections: collections,
                destination: destination ?? .allItems,
                searchText: searchText,
                sort: sort,
                ascending: ascending,
                onAdd: { sheet = .addBookmark() },
                // Menu commands target the item the user last acted on, never
                // the card under the pointer.
                onEdit: { bookmark in
                    commandBookmark = bookmark
                    sheet = bookmark.kind == .text ? .snippetEditor(bookmark) : .editBookmark(bookmark)
                },
                onInfo: { bookmark in
                    commandBookmark = bookmark
                    sheet = .bookmarkInfo(bookmark)
                },
                onOpen: openBookmark,
                onPermanentDelete: { permanentlyDeleting = $0 },
                onError: { errorMessage = $0 },
                onCommandSelection: { commandBookmark = $0 },
                onDropSummary: { sheet = .dropSummary($0) },
                focusedBookmarkID: focusedBookmarkID
            )
            // The highlight fades after a moment.
            .task(id: focusedBookmarkID) {
                guard focusedBookmarkID != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation { focusedBookmarkID = nil }
            }
            .navigationTitle(navigationTitle)
            .searchable(text: $searchText, isPresented: $isSearchPresented, prompt: "Search bookmarks")
            .toolbar {
                LibraryToolbar(
                    sort: $sort,
                    ascending: $ascending,
                    onAdd: { sheet = .addBookmark() },
                    onNewSnippet: { sheet = .snippetEditor(nil) },
                    onAddImages: addImages,
                    onNewCollection: { sheet = .newCollection },
                    onSettings: { sheet = .settings },
                    showEmptyRecentlyDeleted: destination == .recentlyDeleted && hasRecentlyDeletedBookmarks,
                    onEmptyRecentlyDeleted: { emptyingRecentlyDeleted = true },
                    showSurpriseMe: destination != .recentlyDeleted,
                    canSurpriseMe: hasSurpriseCandidates,
                    onSurpriseMe: surpriseMe
                )
            }
            .overlay(alignment: .topLeading) {
                Text(navigationTitle)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .accessibilityIdentifier((destination ?? .allItems).accessibilityIdentifier)
            }
            .overlay(alignment: .topTrailing) {
                if destination == .recentlyDeleted && hasRecentlyDeletedBookmarks {
                    Button("Empty", systemImage: "trash.slash") {
                        emptyingRecentlyDeleted = true
                    }
                    .buttonStyle(.bordered)
                    .padding()
                    .accessibilityIdentifier("recentlyDeleted.empty")
                }
            }
        }
    }

    @ViewBuilder
    private func sheetContent(for destination: SheetDestination) -> some View {
        switch destination {
        case let .addBookmark(initialURL):
            AddBookmarkView(initialURL: initialURL, onViewExisting: { focusBookmark(persistentID: $0) })
        case let .editBookmark(bookmark):
            BookmarkEditorView(bookmark: bookmark)
        case let .bookmarkInfo(bookmark):
            BookmarkInfoView(bookmark: bookmark)
        case let .imageViewer(bookmark):
            ImageViewerView(bookmark: bookmark)
        case .newCollection:
            CollectionEditor()
        case let .editCollection(collection):
            CollectionEditor(collection: collection)
        case .settings:
            SettingsView(onPaywall: { sheet = .paywall })
        case let .shareBookmark(bookmark):
            ShareBookmarkSheet(bookmark: bookmark)
        case let .snippetEditor(bookmark):
            SnippetEditorView(bookmark: bookmark)
        case .paywall:
            PaywallView()
        case let .dropSummary(summary):
            ImportSummaryView(
                summary: summary,
                title: "Links Dropped",
                stoppedFooter: "The remaining links were not saved."
            )
        }
    }

    private var navigationTitle: String {
        guard case let .collection(id) = destination,
              let collection = collections.first(where: { $0.id == id }) else {
            return (destination ?? .allItems).title
        }
        return collection.name
    }

    private var hasRecentlyDeletedBookmarks: Bool {
        bookmarks.contains { $0.deletedAt != nil }
    }

    private var oldestPendingRequest: PendingMetadataRequest? {
        guard let bookmark = bookmarks.first(where: MetadataEnricher.isActivePendingLink) else { return nil }
        return PendingMetadataRequest(id: bookmark.persistentModelID, urlString: bookmark.urlString)
    }

    private var permanentDeletePresented: Binding<Bool> {
        Binding(
            get: { permanentlyDeleting != nil },
            set: { if !$0 { permanentlyDeleting = nil } }
        )
    }

    private var collectionDeletePresented: Binding<Bool> {
        Binding(
            get: { deletingCollection != nil },
            set: { if !$0 { deletingCollection = nil } }
        )
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func addImages() {
        #if os(macOS)
        isAddingImages = true
        #endif
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            if error as? BookmarkRepository.LimitError == .limitReached {
                sheet = .paywall
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func openBookmark(_ bookmark: Bookmark) {
        if bookmark.kind == .image {
            perform { try BookmarkRepository(context: modelContext).markOpened(bookmark) }
            sheet = .imageViewer(bookmark)
            return
        }
        if bookmark.kind == .text {
            perform { try BookmarkRepository(context: modelContext).markOpened(bookmark) }
            sheet = .snippetEditor(bookmark)
            return
        }
        guard let url = URL(string: bookmark.urlString), !bookmark.urlString.isEmpty else { return }
        perform { try BookmarkRepository(context: modelContext).markOpened(bookmark) }
        openURL(url)
    }

    private var surpriseCandidates: [Bookmark] {
        UntuckRules.surpriseCandidates(
            in: bookmarks,
            destination: destination ?? .allItems,
            searchText: searchText
        )
    }

    private var hasSurpriseCandidates: Bool {
        UntuckRules.hasSurpriseCandidates(
            in: bookmarks,
            destination: destination ?? .allItems,
            searchText: searchText
        )
    }

    private func surpriseMe() {
        guard let bookmark = surpriseCandidates.randomElement() else { return }
        openBookmark(bookmark)
    }

    private var commandActions: BookmarkCommandActions {
        // Looked up once for the flags below; the actions look it up again
        // when they run, since the selection can change in between.
        // While a sheet is open, menu commands must not replace it or act on
        // the item behind it. Cmd+Delete in a sheet's text field is "delete
        // to line start", not "Move to Recently Deleted".
        let sheetIsOpen = sheet != nil
        let selected = sheetIsOpen ? nil : visibleCommandBookmark
        return BookmarkCommandActions(
            addLink: { if sheet == nil { sheet = .addBookmark() } },
            addImages: { if sheet == nil { addImages() } },
            focusSearch: { isSearchPresented = true },
            newCollection: { if sheet == nil { sheet = .newCollection } },
            newSnippet: { if sheet == nil { sheet = .snippetEditor(nil) } },
            selectedBookmark: selected,
            canDeleteSelected: selected != nil && selected?.deletedAt == nil,
            openSelected: {
                guard let bookmark = visibleCommandBookmark else { return }
                openBookmark(bookmark)
            },
            shareSelected: {
                guard let bookmark = visibleCommandBookmark else { return }
                sheet = .shareBookmark(bookmark)
            },
            canCopyTextSelected: selected?.kind == .text,
            copyTextSelected: {
                guard let bookmark = visibleCommandBookmark, bookmark.kind == .text else { return }
                SnippetPasteboard.copy(bookmark.snippetBody)
            },
            deleteSelected: {
                guard sheet == nil,
                      let bookmark = visibleCommandBookmark,
                      bookmark.deletedAt == nil else { return }
                perform {
                    try BookmarkRepository(context: modelContext).softDelete(bookmark)
                    commandBookmark = nil
                }
            },
            // Surprise Me can open a snippet or image sheet, which would
            // replace the open one.
            surpriseMe: { if sheet == nil { surpriseMe() } },
            canSurpriseMe: !sheetIsOpen && destination != .recentlyDeleted && hasSurpriseCandidates
        )
    }

    /// Shows one bookmark in the library: switches to a destination that
    /// contains it, clears a search that hides it, then scrolls to and
    /// highlights its card. Keyed by row so equal-id clones stay distinct.
    private func focusBookmark(persistentID: PersistentIdentifier) {
        guard let bookmark = bookmarks.first(where: { $0.persistentModelID == persistentID }),
              bookmark.deletedAt == nil else { return }
        if !(destination ?? .allItems).matches(bookmark, searchText: "") {
            destination = bookmark.collection.map { .collection($0.id) } ?? .allItems
        }
        if !(destination ?? .allItems).matches(bookmark, searchText: searchText) {
            searchText = ""
        }
        commandBookmark = bookmark
        focusedBookmarkID = bookmark.persistentModelID
    }

    /// Focuses the oldest active row with `id`. When none is left, shows
    /// All Items instead.
    @discardableResult
    private func focusBookmark(id: UUID) -> Bookmark? {
        guard let bookmark = bookmarks.first(where: { $0.id == id && $0.deletedAt == nil }) else {
            destination = .allItems
            searchText = ""
            return nil
        }
        focusBookmark(persistentID: bookmark.persistentModelID)
        return bookmark
    }

    private var visibleCommandBookmark: Bookmark? {
        guard let commandBookmark,
              // By row, not by `id`: equal-id clones exist, and a command on
              // one must not act on the other.
              let bookmark = bookmarks.first(where: { $0.persistentModelID == commandBookmark.persistentModelID }),
              (destination ?? .allItems).matches(bookmark, searchText: searchText) else {
            return nil
        }
        return bookmark
    }
}

private enum SheetDestination: Identifiable {
    case addBookmark(initialURL: String = "")
    case editBookmark(Bookmark)
    case bookmarkInfo(Bookmark)
    case imageViewer(Bookmark)
    case newCollection
    case editCollection(BookmarkCollection)
    case settings
    case shareBookmark(Bookmark)
    case snippetEditor(Bookmark?)
    case paywall
    case dropSummary(ImportSummary)

    /// The sheet has text the user typed and would lose if it closed.
    var holdsDraft: Bool {
        switch self {
        case .addBookmark, .editBookmark, .snippetEditor, .newCollection, .editCollection: true
        default: false
        }
    }

    /// Menu bar and Quick Action requests are dropped while this sheet is up.
    /// Settings stays replaceable, as before.
    var blocksAppActions: Bool {
        switch self {
        case .paywall, .dropSummary: true
        default: holdsDraft
        }
    }

    var id: String {
        switch self {
        case .addBookmark: "add-bookmark"
        case let .editBookmark(bookmark): "bookmark-\(bookmark.id)"
        case let .bookmarkInfo(bookmark): "info-\(bookmark.id)"
        case let .imageViewer(bookmark): "viewer-\(bookmark.id)"
        case .newCollection: "new-collection"
        case let .editCollection(collection): "collection-\(collection.id)"
        case .settings: "settings"
        case let .shareBookmark(bookmark): "share-\(bookmark.id)"
        case let .snippetEditor(bookmark): "snippet-\(bookmark?.id.uuidString ?? "new")"
        case .paywall: "paywall"
        case .dropSummary: "drop-summary"
        }
    }
}
