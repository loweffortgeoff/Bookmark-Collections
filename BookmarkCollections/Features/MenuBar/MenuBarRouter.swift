import Foundation
import Observation

/// What a menu bar item, Home Screen Quick Action, App Intent, or Spotlight
/// tap asks the library window to show.
enum MenuBarRequest: Equatable {
    case destination(LibraryDestination)
    case search
    case settings
    case addLink(prefilledURL: String?)
    case saveFromClipboard
    case newSnippet
    /// Open the Photos picker, or the same picker filtered to screenshots.
    case addPhotos
    case addScreenshots
    /// Select and highlight the bookmark with this id (Spotlight).
    case focusBookmark(UUID)
    /// Focus the bookmark, then open its image viewer or snippet, as a card
    /// tap does (Open Bookmark for images and snippets).
    case showBookmark(UUID)
    /// A widget or control route. `delivery` identifies this one tap in the
    /// debug trace. The library admits it only once its scene is active.
    case route(TuckedRoute, delivery: UUID)
}

extension TuckedControlTarget {
    var libraryRequest: MenuBarRequest {
        switch self {
        case .addLink: .addLink(prefilledURL: nil)
        case .addPhotos: .addPhotos
        case .addScreenshots: .addScreenshots
        case .newSnippet: .newSnippet
        case .search: .search
        }
    }
}

/// Mac Settings › Menu Bar. On by default so existing users keep the item.
enum MenuBarPreference {
    static let showsItemKey = "showsMenuBarItem"
}

/// Hands a menu bar or Quick Action choice to the library window. The window
/// may not exist yet (closed, or a cold launch), so the request stays pending
/// until the window consumes it.
@MainActor
@Observable
final class MenuBarRouter {
    /// One router for the app, so the scene delegate and the menu bar share it.
    static let shared = MenuBarRouter()

    private(set) var pending: MenuBarRequest?
    /// Bumps on every request so repeating the same choice still triggers `onChange`.
    private(set) var generation = 0
    /// True while an unsaved draft, the paywall, or a drop summary is up.
    /// The library window keeps it current, so an intent can tell that its
    /// request will be dropped.
    var isBlocked = false

    func request(_ request: MenuBarRequest) {
        pending = request
        generation += 1
    }

    func take() -> MenuBarRequest? {
        defer { pending = nil }
        return pending
    }

    /// Always clears the pending request. Returns nil when `blocked`: a request
    /// that arrives over an unsaved draft, the paywall, or a drop summary is
    /// dropped, not kept (DECISIONS 2026-11-10), so it never fires later.
    func consume(blocked: Bool) -> MenuBarRequest? {
        let request = take()
        return blocked ? nil : request
    }
}
