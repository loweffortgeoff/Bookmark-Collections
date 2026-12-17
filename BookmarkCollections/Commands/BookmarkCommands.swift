import SwiftUI

@MainActor
struct BookmarkCommandActions {
    let addLink: () -> Void
    let addImages: () -> Void
    let addPhotos: () -> Void
    let addScreenshots: () -> Void
    let addFromClipboard: () -> Void
    let focusSearch: () -> Void
    let newCollection: () -> Void
    let newSnippet: () -> Void
    let selectedBookmark: Bookmark?
    let canDeleteSelected: Bool
    let openSelected: () -> Void
    let shareSelected: () -> Void
    let canCopyTextSelected: Bool
    let copyTextSelected: () -> Void
    let deleteSelected: () -> Void
    let surpriseMe: () -> Void
    let canSurpriseMe: Bool
}

private struct BookmarkCommandActionsKey: FocusedValueKey {
    typealias Value = BookmarkCommandActions
}

extension FocusedValues {
    var bookmarkCommandActions: BookmarkCommandActions? {
        get { self[BookmarkCommandActionsKey.self] }
        set { self[BookmarkCommandActionsKey.self] = newValue }
    }
}

struct BookmarkCommands: Commands {
    /// Settings… goes through the router, not a focused action, so it still
    /// works when the library window is closed (spec §4.1).
    let router: MenuBarRouter
    @FocusedValue(\.bookmarkCommandActions) private var actions
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    @AppStorage(LibraryViewMode.storageKey) private var viewMode: LibraryViewMode = .grid
    #endif

    var body: some Commands {
        #if os(macOS)
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") {
                router.request(.settings)
                openWindow(id: LibraryWindow.id)
            }
            .keyboardShortcut(",", modifiers: .command)
        }
        #endif

        CommandGroup(replacing: .newItem) {
            Button("Add Link") { actions?.addLink() }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(actions == nil)
            Button("New Snippet") { actions?.newSnippet() }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(actions == nil)
            Button("Add Photos…") { actions?.addPhotos() }
                .disabled(actions == nil)
            Button("Add Screenshots…") { actions?.addScreenshots() }
                .disabled(actions == nil)
            Button("Add Image Files…") { actions?.addImages() }
                .disabled(actions == nil)
            Button("Add from Clipboard") { actions?.addFromClipboard() }
                .disabled(actions == nil)
            Button("New Collection") { actions?.newCollection() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(actions == nil)
        }

        CommandGroup(after: .textEditing) {
            Button("Find") { actions?.focusSearch() }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(actions == nil)
        }

        #if os(macOS)
        CommandGroup(after: .toolbar) {
            Button("as Grid") { viewMode = .grid }
                .keyboardShortcut("1", modifiers: .command)
            Button("as List") { viewMode = .list }
                .keyboardShortcut("2", modifiers: .command)
        }
        #endif

        CommandMenu("Bookmark") {
            Button("Open") { actions?.openSelected() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(actions?.selectedBookmark == nil)
            Button("Share") { actions?.shareSelected() }
                .disabled(actions?.selectedBookmark == nil)
            Button("Copy Text") { actions?.copyTextSelected() }
                .disabled(actions?.canCopyTextSelected != true)
            Button("Surprise Me") { actions?.surpriseMe() }
                .disabled(actions?.canSurpriseMe != true)
            Divider()
            Button("Move to Recently Deleted") { actions?.deleteSelected() }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(actions?.canDeleteSelected != true)
        }
    }
}
