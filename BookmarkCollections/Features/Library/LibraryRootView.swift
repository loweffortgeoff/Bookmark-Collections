import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit
#if os(macOS)
import AppKit
#endif

struct LibraryRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    // Unsorted on purpose: sorting in the store carries every stored image
    // through SQLite's sorter. Callers that need the oldest use Bookmark.isOlder.
    @Query private var bookmarks: [Bookmark]
    @Query(sort: [SortDescriptor(\BookmarkCollection.sortPosition), SortDescriptor(\BookmarkCollection.id)])
    private var collections: [BookmarkCollection]

    @State private var destination: LibraryDestination? = .allItems
    @State private var columns: NavigationSplitViewVisibility = .automatic
    @State private var quickFilter: LibraryDestination = .allItems
    @State private var searchText = ""
    @State private var isSearchPresented = false
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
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
    @Environment(SyncHealthMonitor.self) private var syncHealth
    @Environment(\.scenePhase) private var scenePhase
    @State private var isAddingImages = false
    /// The collection the Files picker files into, fixed when it opens.
    @State private var fileImportTarget: BookmarkCollection?
    @State private var photoPresentation = ImagePickerPresentation()
    @State private var imageScanRunToken = 0
    #if os(iOS)
    @State private var pendingClipboardSave = false
    #endif

    // The collapsed iPad toolbar button can accept a Search route without
    // exposing an editable field. Keep the native field available in wide layouts.
    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        if horizontalSizeClass == .regular {
            return .navigationBarDrawer(displayMode: .always)
        }
        #endif
        return .automatic
    }

    var body: some View {
        let pendingRequest = oldestPendingRequest
        let imageScanTrigger = ImageScanTrigger(
            isActive: scenePhase == .active,
            runToken: imageScanRunToken
        )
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
            .task(id: imageScanTrigger) {
                guard imageScanTrigger.isActive else { return }
                // One Spotlight reindex after the backfill, not one per image.
                SpotlightSync.shared.pause()
                defer { SpotlightSync.shared.resume() }
                try? await ImageTextScanner(context: modelContext).scanAllPending()
            }
            .onChange(of: hasPendingImageScan) { wasPending, isPending in
                if !wasPending && isPending {
                    imageScanRunToken += 1
                }
            }
            .onChange(of: syncHealth.lastPullDate) { _, _ in
                if !hasPendingImageScan {
                    imageScanRunToken += 1
                }
            }
            #if os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                if !hasPendingImageScan {
                    imageScanRunToken += 1
                }
            }
            #endif
            .onAppear(perform: consumeMenuBarRequest)
            .onChange(of: menuBarRouter.generation) { consumeMenuBarRequest() }
            .onChange(of: blocksIncomingRequests, initial: true) { _, blocked in
                menuBarRouter.isBlocked = blocked
            }
            // A widget route waits for an active scene (see consume).
            .onChange(of: scenePhase) { consumeMenuBarRequest() }
            .onDisappear { menuBarRouter.isBlocked = false }
            #if os(iOS)
            .onChange(of: scenePhase) { openPendingClipboardSave() }
            #endif
            .onChange(of: visibleCommandBookmark?.id) { _, bookmarkID in
                if bookmarkID == nil { commandBookmark = nil }
            }
            .modifier(ImageImportPickers(
                isAddingImages: $isAddingImages,
                fileImportTarget: fileImportTarget,
                photoPresentation: $photoPresentation,
                perform: perform,
                onSummary: handleImageImport,
                onError: { errorMessage = $0 }
            ))
    }

    private func consumeMenuBarRequest() {
        // A menu bar or Quick Action request must not close an editor with
        // unsaved text, the paywall, or a drop summary. It is dropped, not
        // kept: a kept request would fire later, when the user no longer
        // expects it. The window still comes forward.
        guard let pending = menuBarRouter.pending else { return }
        if case let .route(_, delivery) = pending, scenePhase != .active {
            // Cold launch or resume: present once the scene is active.
            RouteTrace.log("waiting-for-scene", delivery: delivery)
            return
        }
        guard let request = menuBarRouter.consume(blocked: blocksIncomingRequests) else {
            if case let .route(route, delivery) = pending {
                RouteTrace.log("blocked", delivery: delivery, action: route.actionName)
            }
            return
        }
        if case .route(.openLibrary, _) = request {
            present(request)
            return
        }
        sheet = nil
        present(request)
    }

    private func present(_ request: MenuBarRequest) {
        switch request {
        case let .route(route, delivery):
            RouteTrace.log("admitted", delivery: delivery, action: route.actionName)
            performRoute(route, delivery: delivery)
        case let .destination(target):
            quickFilter = .allItems
            destination = target
            searchText = ""
        case .search:
            quickFilter = .allItems
            destination = .allItems
            isSearchPresented = true
        case .settings:
            sheet = .settings(SettingsFilePresentation())
        case let .addLink(url):
            sheet = .addBookmark(initialURL: url ?? "")
        case .newSnippet:
            sheet = .snippetEditor(nil)
        case .addPhotos:
            addPhotos(.photos)
        case .addScreenshots:
            addPhotos(.screenshots)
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

    /// Requests are dropped while any of these is up: a draft, the paywall
    /// or a drop summary (`blocksAppActions`), a Photos or Files picker, or
    /// a delete confirmation.
    private var blocksIncomingRequests: Bool {
        sheet?.blocksAppActions == true
            || photoPresentation.isPresented || isAddingImages
            || permanentlyDeleting != nil || deletingCollection != nil || emptyingRecentlyDeleted
    }

    /// A widget or control route, after admission. A bookmark is checked
    /// against the live library now, and marked opened only once it is
    /// shown or handed to the browser.
    private func performRoute(_ route: TuckedRoute, delivery: UUID) {
        switch route {
        case let .action(target):
            present(target.libraryRequest)
            RouteTrace.log("presented", delivery: delivery, action: route.actionName)
        case .recent: present(.destination(.allItems))
        case .favorites: present(.destination(.favorites))
        case .forgotten: present(.destination(.forgotten))
        case let .collection(id):
            guard collections.contains(where: { $0.id == id }) else {
                errorMessage = String(localized: "Collection unavailable. Edit the widget to choose another collection.")
                MyTucksRefresh.shared.schedule()
                return
            }
            present(.destination(.collection(id)))
        case .openLibrary:
            // Bringing or reopening the library window is the complete action.
            RouteTrace.log("presented", delivery: delivery, action: route.actionName)
        case let .bookmark(id):
            let repository = BookmarkRepository(context: modelContext)
            switch WidgetRouteResolution.resolve(id, in: bookmarks) {
            case let .image(bookmark):
                focusBookmark(persistentID: bookmark.persistentModelID)
                sheet = .imageViewer(bookmark)
                perform { try repository.markOpened(bookmark) }
                RouteTrace.log("presented", delivery: delivery, action: "bookmark-image")
            case let .snippet(bookmark):
                focusBookmark(persistentID: bookmark.persistentModelID)
                sheet = .snippetEditor(bookmark)
                perform { try repository.markOpened(bookmark) }
                RouteTrace.log("presented", delivery: delivery, action: "bookmark-snippet")
            case let .link(bookmark, url):
                let completion = WidgetRouteResolution.linkCompletion { accepted in
                    guard accepted else {
                        RouteTrace.log("handoff-refused", delivery: delivery, action: "bookmark-link")
                        return
                    }
                    perform { try repository.markOpened(bookmark) }
                    RouteTrace.log("handed-off", delivery: delivery, action: "bookmark-link")
                }
                openURL(url, completion: completion)
            case .unavailable, .invalidLink:
                RouteTrace.log("unavailable", delivery: delivery, action: route.actionName)
                errorMessage = String(localized: "This item is no longer available in Tucked.")
                MyTucksRefresh.shared.schedule()
                #if !TUCKED_MAC_SCREENSHOTS
                WidgetCenter.shared.reloadAllTimelines()
                #endif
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

    private var showsQuickFilters: Bool {
        guard destination == .allItems else { return false }
        #if os(iOS)
        if horizontalSizeClass == .compact { return true }
        #endif
        return columns == .detailOnly
    }

    private var browsingDestination: LibraryDestination {
        showsQuickFilters ? quickFilter : (destination ?? .allItems)
    }

    private var navigationView: some View {
        NavigationSplitView(columnVisibility: $columns) {
            CollectionListView(
                bookmarks: bookmarks,
                selection: $destination,
                onCreate: { sheet = .newCollection },
                onEdit: { sheet = .editCollection($0) },
                onDelete: { deletingCollection = $0 },
                onSettings: { sheet = .settings(SettingsFilePresentation()) }
            )
            .navigationTitle("Bookmarks")
        } detail: {
            LibraryGridView(
                bookmarks: bookmarks,
                collections: collections,
                destination: browsingDestination,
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
                focusedBookmarkID: focusedBookmarkID,
                quickFilter: showsQuickFilters ? $quickFilter : nil
            )
            // The highlight fades after a moment.
            .task(id: focusedBookmarkID) {
                guard focusedBookmarkID != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation { focusedBookmarkID = nil }
            }
            .onChange(of: showsQuickFilters) { if !showsQuickFilters { quickFilter = .allItems } }
            .navigationTitle(navigationTitle)
            .searchable(text: $searchText, isPresented: $isSearchPresented, placement: searchPlacement, prompt: "Search bookmarks")
            .toolbar {
                LibraryToolbar(
                    sort: $sort,
                    ascending: $ascending,
                    onAdd: { sheet = .addBookmark() },
                    onNewSnippet: { sheet = .snippetEditor(nil) },
                    onAddPhotos: { addPhotos(.photos) },
                    onAddScreenshots: { addPhotos(.screenshots) },
                    onAddImages: addImages,
                    onAddFromClipboard: { addFromClipboard(into: $0 ?? menuTargetCollection) },
                    collections: collections,
                    onNewCollection: { sheet = .newCollection },
                    onSettings: { sheet = .settings(SettingsFilePresentation()) },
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
        case let .addBookmark(initialURL, collectionID):
            AddBookmarkView(
                initialURL: initialURL,
                initialCollectionID: collectionID,
                onViewExisting: { focusBookmark(persistentID: $0) }
            )
        case let .editBookmark(bookmark):
            BookmarkEditorView(bookmark: bookmark)
        case let .bookmarkInfo(bookmark):
            BookmarkInfoView(
                bookmark: bookmark,
                onSaveLink: { sheet = .addBookmark(initialURL: $0) }
            )
        case let .imageViewer(bookmark):
            ImageViewerView(bookmark: bookmark)
        case .newCollection:
            CollectionEditor()
        case let .editCollection(collection):
            CollectionEditor(collection: collection)
        case let .settings(files):
            SettingsView(files: files, onPaywall: { sheet = .paywall })
        case let .shareBookmark(bookmark):
            ShareBookmarkSheet(bookmark: bookmark)
        case let .snippetEditor(bookmark):
            SnippetEditorView(bookmark: bookmark)
        case .paywall:
            PaywallView()
        case let .dropSummary(summary):
            ImportSummaryView(
                summary: summary,
                title: summary.imageCount > 0 ? "Items Dropped" : "Links Dropped",
                stoppedFooter: summary.imageCount > 0
                    ? "The remaining items were not saved."
                    : "The remaining links were not saved."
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
        guard let bookmark = bookmarks.filter(MetadataEnricher.isActivePendingLink)
            .min(by: Bookmark.isOlder) else { return nil }
        return PendingMetadataRequest(id: bookmark.persistentModelID, urlString: bookmark.urlString)
    }

    private var hasPendingImageScan: Bool {
        bookmarks.contains(where: ImageTextScanner.isActiveUnscannedImage)
    }

    private struct ImageScanTrigger: Equatable {
        let isActive: Bool
        let runToken: Int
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

    /// New images and clipboard items go into the open collection, and into
    /// no collection from any other destination (the F22 rule).
    private var menuTargetCollection: BookmarkCollection? {
        ImagePickerPresentation.targetCollection(for: destination, in: collections)
    }

    private func addImages() {
        fileImportTarget = menuTargetCollection
        isAddingImages = true
    }

    private func addPhotos(_ picker: ImageLibraryPicker) {
        photoPresentation.present(picker, destination: destination, collections: collections)
    }

    private func addFromClipboard(into collection: BookmarkCollection?) {
        switch ClipboardURLAssist.readForAddFromClipboard() {
        case let .link(url):
            sheet = .addBookmark(initialURL: url, collectionID: collection?.id)
        case let .image(data):
            let summary = ImageImportService(context: modelContext).importItems(
                [ImageImportItem(data: data, title: nil, label: "Clipboard image")],
                into: collection
            )
            handleImageImport(summary, total: 1)
        case .none:
            errorMessage = "The clipboard has no link or image."
        }
    }

    /// At the limit the saved images stay and the paywall opens (F18).
    /// A slow Photos import can finish after the user opened another
    /// sheet; the paywall never replaces it, so a draft is not lost.
    private func handleImageImport(_ summary: ImportSummary, total: Int) {
        if summary.stoppedAtLimit {
            if sheet == nil { sheet = .paywall }
        } else if !summary.failedLines.isEmpty {
            errorMessage = "Could not add \(summary.failedLines.count) of \(total) images."
        }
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
            destination: browsingDestination,
            searchText: searchText
        )
    }

    private var hasSurpriseCandidates: Bool {
        UntuckRules.hasSurpriseCandidates(
            in: bookmarks,
            destination: browsingDestination,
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
            addLink: { if sheet == nil && !blocksIncomingRequests { sheet = .addBookmark() } },
            addImages: { if sheet == nil && !blocksIncomingRequests { addImages() } },
            addPhotos: { if sheet == nil && !blocksIncomingRequests { addPhotos(.photos) } },
            addScreenshots: { if sheet == nil && !blocksIncomingRequests { addPhotos(.screenshots) } },
            addFromClipboard: { if sheet == nil && !blocksIncomingRequests { addFromClipboard(into: menuTargetCollection) } },
            focusSearch: { isSearchPresented = true },
            newCollection: { if sheet == nil && !blocksIncomingRequests { sheet = .newCollection } },
            newSnippet: { if sheet == nil && !blocksIncomingRequests { sheet = .snippetEditor(nil) } },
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
        if !quickFilter.includes(bookmark) { quickFilter = .allItems }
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
        guard let bookmark = bookmarks.filter({ $0.id == id && $0.deletedAt == nil })
            .min(by: Bookmark.isOlder) else {
            quickFilter = .allItems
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
              browsingDestination.matches(bookmark, searchText: searchText) else {
            return nil
        }
        return bookmark
    }
}
