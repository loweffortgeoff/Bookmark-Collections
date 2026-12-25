import SwiftData
import SwiftUI

struct CollectionListView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: [SortDescriptor(\BookmarkCollection.sortPosition), SortDescriptor(\BookmarkCollection.id)])
    private var collections: [BookmarkCollection]

    /// The library's own rows, for the counts. A second query here would load
    /// every stored image again after each save.
    let bookmarks: [Bookmark]
    @Binding var selection: LibraryDestination?
    let onCreate: () -> Void
    let onEdit: (BookmarkCollection) -> Void
    let onDelete: (BookmarkCollection) -> Void
    let onSettings: () -> Void

    var body: some View {
        sidebarList
            #if os(macOS)
            // A footer button, not a List row, so the native sidebar holds
            // (DECISIONS 2026-12-07).
            .modifier(SidebarFooter { settingsFooter })
            #else
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gear", action: onSettings)
                        .accessibilityIdentifier("sidebar.settings")
                }
            }
            #endif
    }

    #if os(macOS)
    private var settingsFooter: some View {
        HStack {
            Button(action: onSettings) {
                Image(systemName: "gear")
                    .font(.title3)
            }
            .buttonStyle(.borderless)
            .help("Settings")
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("sidebar.settings")
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
    #endif

    private var sidebarList: some View {
        let counts = LibraryDestination.counts(in: bookmarks)
        return List(selection: $selection) {
            Section {
                destinationRow(.allItems, title: "All Items", identifier: "destination.allItems", count: counts[.allItems, default: 0])
                destinationRow(.images, title: "Images", identifier: "destination.images", count: counts[.images, default: 0])
                destinationRow(.links, title: "Links", identifier: "destination.links", count: counts[.links, default: 0])
                destinationRow(.snippets, title: "Snippets", identifier: "destination.snippets", count: counts[.snippets, default: 0])
                destinationRow(.favorites, title: "Favorites", identifier: "destination.favorites", count: counts[.favorites, default: 0])
                destinationRow(.forgotten, title: "Forgotten", identifier: "destination.forgotten", count: counts[.forgotten, default: 0])
            } header: {
                Text("Library")
                    .padding(.top, 2)
            }

            Section {
                if collections.isEmpty {
                    Button("Create Collection", systemImage: "folder.badge.plus", action: onCreate)
                } else {
                    ForEach(Array(collections.enumerated()), id: \.element.persistentModelID) { index, collection in
                        let destination = LibraryDestination.collection(collection.id)
                        destinationRow(
                            destination,
                            title: collection.name,
                            symbolName: collection.resolvedSymbolName,
                            identifier: index == 0
                                ? "destination.collections"
                                : "destination.collection.\(collection.id)",
                            count: counts[destination, default: 0]
                        )
                        .contextMenu {
                            Button("Edit") { onEdit(collection) }
                            Button("Delete", role: .destructive) { onDelete(collection) }
                        }
                    }
                }
            } header: {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text("Collections")
                            .fixedSize()
                        Spacer()
                        newCollectionButton
                    }
                    VStack(alignment: .leading) {
                        Text("Collections")
                            .fixedSize(horizontal: true, vertical: false)
                        newCollectionButton
                    }
                }
                .padding(.top, 2)
            }

            Section {
                destinationRow(
                    .recentlyDeleted,
                    title: "Recently Deleted",
                    identifier: "destination.recentlyDeleted",
                    count: nil
                )
            }
        }
        .listStyle(.sidebar)
    }

    private var newCollectionButton: some View {
        Button(action: onCreate) {
            Image(systemName: "plus")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New Collection")
    }

    private func destinationRow(
        _ destination: LibraryDestination,
        title: String,
        symbolName: String? = nil,
        identifier: String,
        count: Int?
    ) -> some View {
        let iconName = symbolName ?? destination.systemImage
        return VStack(alignment: .leading, spacing: 4) {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    Image(systemName: iconName)
                        .foregroundStyle(selection == destination ? Color.primary : Color.accentColor)
                    Spacer()
                    if let count {
                        Text(count, format: .number)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label {
                    Text(title)
                } icon: {
                    if selection == destination {
                        Image(systemName: iconName)
                    } else {
                        Image(systemName: iconName)
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
        .modifier(OptionalCountBadge(count: dynamicTypeSize.isAccessibilitySize ? nil : count))
        .listRowInsets(dynamicTypeSize.isAccessibilitySize ? EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0) : nil)
        .tag(destination)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(count?.formatted(.number) ?? "")
        .accessibilityIdentifier(identifier)
    }
}

#if os(macOS)
/// Pins the footer below the sidebar list. On macOS 26 and later a safe-area
/// bar gets the system scroll-edge effect, so rows that scroll under it fade
/// out. Earlier systems use a plain inset with a bar background.
private struct SidebarFooter<Footer: View>: ViewModifier {
    @ViewBuilder let footer: () -> Footer

    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.safeAreaBar(edge: .bottom, content: footer)
        } else {
            content.safeAreaInset(edge: .bottom) {
                footer().background(.bar)
            }
        }
    }
}
#endif

private struct OptionalCountBadge: ViewModifier {
    let count: Int?

    func body(content: Content) -> some View {
        if let count {
            content.badge(count)
        } else {
            content
        }
    }
}
