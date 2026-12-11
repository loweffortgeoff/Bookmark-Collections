import SwiftUI

struct LibraryToolbar: ToolbarContent {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    @Binding var sort: BookmarkSort
    @Binding var ascending: Bool
    let onAdd: () -> Void
    let onNewSnippet: () -> Void
    let onAddImages: () -> Void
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

            Menu {
                Picker("Sort By", selection: $sort) {
                    Text("Date Added").tag(BookmarkSort.dateAdded)
                    Text("Date Modified").tag(BookmarkSort.dateModified)
                    Text("Title").tag(BookmarkSort.title)
                    Text("Domain").tag(BookmarkSort.domain)
                    Text("Last Opened").tag(BookmarkSort.lastOpened)
                }
                Toggle("Ascending", isOn: $ascending)
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
            }

            Menu {
                Button("Add Link", systemImage: "link", action: onAdd)
                Button("New Snippet", systemImage: "text.quote", action: onNewSnippet)
                #if os(macOS)
                Button("Add Images…", systemImage: "photo.badge.plus", action: onAddImages)
                #endif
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
