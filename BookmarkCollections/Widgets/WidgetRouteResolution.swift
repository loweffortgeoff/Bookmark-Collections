import Foundation

/// What a widget's bookmark route opens, decided from the live library at
/// the moment the library admits the route. Never from widget data.
enum WidgetRouteResolution {
    case image(Bookmark)
    case snippet(Bookmark)
    case link(Bookmark, URL)
    /// Missing, in Recently Deleted, or permanently deleted.
    case unavailable
    /// The saved link is not a web URL Tucked can hand to the browser.
    case invalidLink

    // Launch Services can invoke SwiftUI's completion on its own queue.
    // Only the acceptance flag crosses back to the library's main actor.
    static func linkCompletion(
        _ handle: @escaping @MainActor @Sendable (Bool) -> Void
    ) -> @Sendable (Bool) -> Void {
        { accepted in
            Task { @MainActor in handle(accepted) }
        }
    }

    /// `bookmarks` must be sorted oldest first, as the library query is, so
    /// a duplicate id resolves to the oldest active row, like
    /// `IntentLibrary.activeBookmark(id:)`.
    static func resolve(_ id: UUID, in bookmarks: [Bookmark]) -> WidgetRouteResolution {
        guard let bookmark = bookmarks.first(where: { $0.id == id && $0.deletedAt == nil }) else {
            return .unavailable
        }
        switch bookmark.kind {
        case .image:
            return .image(bookmark)
        case .text:
            return .snippet(bookmark)
        case .link:
            guard let url = URL(string: bookmark.urlString),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  url.host?.isEmpty == false else { return .invalidLink }
            return .link(bookmark, url)
        }
    }
}
