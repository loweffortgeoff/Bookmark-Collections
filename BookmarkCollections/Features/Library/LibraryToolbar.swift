import SwiftUI

struct LibraryToolbar: ToolbarContent {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @AppStorage(LibraryViewMode.storageKey) private var viewMode: LibraryViewMode = .grid

    @AppStorage(LibraryDensity.key) private var density: LibraryDensity = .comfortable
    @Binding var sort: BookmarkSort
    @Binding var ascending: Bool
    let onAdd: () -> Void
    let onNewSnippet: () -> Void
    let onAddPhotos: () -> Void
    let onAddScreenshots: () -> Void
    let onAddImages: () -> Void
    /// Nil means the menu's default target: the open collection, if any.
    let onAddFromClipboard: (BookmarkCollection?) -> Void
    let collections: [BookmarkCollection]
    let onNewCollection: () -> Void
    let onSettings: () -> Void
    let showEmptyRecentlyDeleted: Bool
    let onEmptyRecentlyDeleted: () -> Void
    let showSurpriseMe: Bool
    let canSurpriseMe: Bool
    let onSurpriseMe: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if showEmptyRecentlyDeleted {
                Button(role: .destructive, action: onEmptyRecentlyDeleted) {
                    Label("Empty Recently Deleted", systemImage: "trash.slash")
                }
            }

            if showSurpriseMe {
                Button(action: onSurpriseMe) {
                    Label("Surprise me", systemImage: "shuffle")
                }
                .disabled(!canSurpriseMe)
                .accessibilityIdentifier("library.surpriseMe")
            }

            #if os(macOS)
            Picker("View", selection: $viewMode) {
                ForEach(LibraryViewMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.systemImage)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("View Mode")
            .accessibilityIdentifier("library.viewMode")
            #endif

            Menu {
                Picker("Sort By", selection: $sort) {
                    Text("Date Added").tag(BookmarkSort.dateAdded)
                    Text("Date Modified").tag(BookmarkSort.dateModified)
                    Text("Title").tag(BookmarkSort.title)
                    Text("Domain").tag(BookmarkSort.domain)
                    Text("Last Opened").tag(BookmarkSort.lastOpened)
                }
                Toggle("Ascending", isOn: $ascending)
                if LibraryDensity.supported && viewMode == .grid {
                    Picker("Grid Density", selection: $density) {
                        ForEach(LibraryDensity.allCases, id: \.self) { value in
                            Text(value.title).tag(value)
                        }
                    }
                    .accessibilityIdentifier("library.density")
                }
                #if os(iOS)
                Divider()
                Picker("View", selection: $viewMode) {
                    ForEach(LibraryViewMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.systemImage)
                            .tag(mode)
                    }
                }
                #endif
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
            }
            .accessibilityIdentifier("library.sortMenu")

            Menu {
                // Order follows spec §5.2.
                Button("New Snippet", systemImage: "text.quote", action: onNewSnippet)
                Button("Add Link", systemImage: "link", action: onAdd)
                Button("Add Photos…", systemImage: "photo.on.rectangle", action: onAddPhotos)
                Button("Add Screenshots…", systemImage: "camera.viewfinder", action: onAddScreenshots)
                Button("Add Image Files…", systemImage: "photo.badge.plus", action: onAddImages)
                Divider()
                Button("Add from Clipboard", systemImage: "doc.on.clipboard") { onAddFromClipboard(nil) }
                if !collections.isEmpty {
                    Menu("Add from Clipboard to Collection", systemImage: "folder") {
                        ForEach(collections, id: \.persistentModelID) { collection in
                            Button(collection.name, systemImage: collection.resolvedSymbolName) {
                                onAddFromClipboard(collection)
                            }
                        }
                    }
                }
                Divider()
                Button(
                    dynamicTypeSize.isAccessibilitySize ? LocalizedStringKey("New 📁") : LocalizedStringKey("New Collection"),
                    systemImage: "folder.badge.plus",
                    action: onNewCollection
                )
                .accessibilityLabel("New Collection")
                #if os(iOS)
                // iPhone opens on All Items, so the sidebar gear is a back
                // tap away. Keep Settings here when compact (spec §4.1).
                if horizontalSizeClass == .compact {
                    Divider()
                    Button("Settings", systemImage: "gear", action: onSettings)
                }
                #endif
            } label: {
                Label("Add", systemImage: "plus")
            }
            .accessibilityIdentifier("library.addMenu")
        }
    }
}
