import Foundation

/// Every error an App Intent or entity query can show. The text is what Siri
/// says and Shortcuts shows.
enum IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    case libraryUnavailable
    case bookmarkMissing
    case collectionMissing
    case invalidURL
    case limitReached
    case routeBlocked

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .libraryUnavailable: "Tucked couldn't open your library."
        case .bookmarkMissing: "That bookmark is no longer in Tucked."
        case .collectionMissing: "That collection is no longer in Tucked."
        case .invalidURL: "That doesn't look like a web address."
        case .limitReached:
            "You've saved 10 bookmarks, the free limit. Unlock Tucked for Life in Tucked to save more."
        case .routeBlocked:
            "Tucked has something open, so it couldn't go there. Finish or close it, then try again."
        }
    }
}

extension IntentLibrary {
    /// An `IntentLibrary` on the shared container's main context.
    static func shared() throws -> IntentLibrary {
        guard let container = LibraryStore.shared else { throw IntentFailure.libraryUnavailable }
        return IntentLibrary(context: container.mainContext)
    }
}
