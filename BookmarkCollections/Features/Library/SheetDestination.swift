import Foundation
import Observation

/// One instance per Settings sheet. The router reads the same state as the file panels.
@Observable
final class SettingsFilePresentation {
    var isImporting = false
    var importSummary: ImportSummary?
    var isPreparingExport = false
    var isExporting = false

    var blocksAppActions: Bool {
        isImporting || importSummary != nil || isPreparingExport || isExporting
    }
}

enum SheetDestination: Identifiable {
    case addBookmark(initialURL: String = "", collectionID: UUID? = nil)
    case editBookmark(Bookmark)
    case bookmarkInfo(Bookmark)
    case imageViewer(Bookmark)
    case newCollection
    case editCollection(BookmarkCollection)
    case settings(SettingsFilePresentation)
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
    /// Plain Settings stays replaceable until a file operation starts.
    var blocksAppActions: Bool {
        switch self {
        case .paywall, .dropSummary: true
        case let .settings(files): files.blocksAppActions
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
