import AppIntents
import Foundation

// Navigation intents. Only OpenCollectionIntent and the hidden
// ShowBookmarkInTuckedIntent bring Tucked forward. The deployment floor is
// iOS 18 / macOS 15, so they use openAppWhenRun (supportedModes is 26+).

struct OpenCollectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Collection"
    static let description = IntentDescription(
        "Opens Tucked to a collection or to a built-in view such as Favorites or Forgotten.",
        categoryName: "Open",
        searchKeywords: ["show", "go to", "library", "folder"]
    )
    static let openAppWhenRun = true

    @Parameter(title: "Collection", description: "The collection to open. Used when both are set.")
    var collection: CollectionAppEntity?

    @Parameter(title: "Library View", description: "A built-in view, such as All Items or Favorites.")
    var destination: LibraryDestinationAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$collection) in Tucked") {
            \.$destination
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let target: LibraryDestination
        if let collection {
            guard (try IntentLibrary.shared()).collection(id: collection.id) != nil else {
                throw IntentFailure.collectionMissing
            }
            target = .collection(collection.id)
        } else {
            target = destination?.destination ?? .allItems
        }
        try OpenRoute.request(.destination(target))
        return .result()
    }
}

/// iOS 18.2 / macOS 15.2+: one perform hands off to either the browser or
/// Tucked, which needs the type-erased `result(opensIntent:)`.
@available(iOS 18.2, macOS 15.2, *)
struct OpenBookmarkIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Bookmark"
    static let description = IntentDescription(
        "Opens a Tucked bookmark: a link opens in your browser, and an image or snippet opens in Tucked.",
        categoryName: "Open",
        searchKeywords: ["show", "view", "launch", "browser"]
    )

    @Parameter(title: "Bookmark", description: "The bookmark to open.")
    var bookmark: BookmarkAppEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$bookmark)")
    }

    init() {}

    /// For the rows of a live result card (`Button(intent:)`).
    init(bookmark: BookmarkAppEntity) {
        self.bookmark = bookmark
    }

    // `OpensIntent` must be in the signature, or the system drops the
    // hand-off ("perform() returned types not declared in method signature").
    func perform() async throws -> some IntentResult & OpensIntent {
        let id = bookmark.id
        let linkURL: URL? = try await MainActor.run {
            let library = try IntentLibrary.shared()
            guard let bookmark = library.activeBookmark(id: id) else { throw IntentFailure.bookmarkMissing }
            guard bookmark.kind == .link else { return nil }
            guard let url = URL(string: bookmark.urlString), !bookmark.urlString.isEmpty else {
                throw IntentFailure.invalidURL
            }
            try library.repository.markOpened(bookmark)
            return url
        }
        // A link goes to the browser and Tucked stays in the background. An
        // image or snippet opens in Tucked.
        if let linkURL {
            return Self.opening(OpenURLIntent(linkURL))
        }
        return Self.opening(ShowBookmarkInTuckedIntent(bookmarkID: id))
    }

    /// One result type for both hand-offs, so `perform` can return either.
    private static func opening(_ intent: some AppIntent) -> IntentResultContainer<Never, Never, Never, Never> {
        .result(opensIntent: intent)
    }
}

/// Opens an image or snippet inside Tucked. Open Bookmark hands off to it;
/// it is not listed in Shortcuts on its own.
struct ShowBookmarkInTuckedIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Bookmark in Tucked"
    static let description = IntentDescription("Opens an image or snippet in Tucked.")
    static let openAppWhenRun = true
    static let isDiscoverable = false

    @Parameter(title: "Bookmark ID")
    var bookmarkID: String

    init() {}

    init(bookmarkID: UUID) {
        self.bookmarkID = bookmarkID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: bookmarkID) else { throw IntentFailure.bookmarkMissing }
        let library = try IntentLibrary.shared()
        guard let bookmark = library.activeBookmark(id: id) else { throw IntentFailure.bookmarkMissing }
        try OpenRoute.request(.showBookmark(id))
        try library.repository.markOpened(bookmark)
        return .result()
    }
}

enum OpenRoute {
    /// Hands `request` to the library window. When a draft, the paywall, or a
    /// drop summary is up, the window would drop it, so this throws
    /// `routeBlocked` instead of reporting success. Tucked is already in
    /// front, so the user sees what is blocking.
    @MainActor
    static func request(_ request: MenuBarRequest) throws {
        guard !MenuBarRouter.shared.isBlocked else { throw IntentFailure.routeBlocked }
        MenuBarRouter.shared.request(request)
    }
}
