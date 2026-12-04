import AppIntents

/// Bookmark kind as Shortcuts shows it. Raw values are frozen once shipped.
enum BookmarkKindAppEnum: String, AppEnum {
    case link, image, snippet

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Bookmark Kind",
        numericFormat: "\(placeholder: .int) bookmark kinds"
    )

    static let caseDisplayRepresentations: [BookmarkKindAppEnum: DisplayRepresentation] = [
        .link: DisplayRepresentation(title: "Link", image: .init(systemName: "link")),
        .image: DisplayRepresentation(title: "Image", image: .init(systemName: "photo")),
        .snippet: DisplayRepresentation(title: "Snippet", image: .init(systemName: "text.quote"))
    ]

    init(_ kind: Bookmark.Kind) {
        switch kind {
        case .link: self = .link
        case .image: self = .image
        case .text: self = .snippet
        }
    }

    var kind: Bookmark.Kind {
        switch self {
        case .link: .link
        case .image: .image
        case .snippet: .text
        }
    }

    var systemImage: String {
        switch self {
        case .link: "link"
        case .image: "photo"
        case .snippet: "text.quote"
        }
    }
}

/// Sort order for Find Bookmarks. Raw values are frozen once shipped.
enum BookmarkSortAppEnum: String, AppEnum {
    case dateAdded, dateModified, lastOpened, title

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Bookmark Sort Order",
        numericFormat: "\(placeholder: .int) sort orders"
    )

    static let caseDisplayRepresentations: [BookmarkSortAppEnum: DisplayRepresentation] = [
        .dateAdded: "Date Added",
        .dateModified: "Date Modified",
        .lastOpened: "Last Opened",
        .title: "Title"
    ]

    var sort: IntentSort {
        switch self {
        case .dateAdded: .dateAdded
        case .dateModified: .dateModified
        case .lastOpened: .lastOpened
        case .title: .title
        }
    }
}

/// Tucked's built-in library views. Raw values are frozen once shipped.
enum LibraryDestinationAppEnum: String, AppEnum {
    case allItems, favorites, links, images, snippets, forgotten, recentlyDeleted

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Library View",
        numericFormat: "\(placeholder: .int) library views"
    )

    static let caseDisplayRepresentations: [LibraryDestinationAppEnum: DisplayRepresentation] = [
        .allItems: DisplayRepresentation(title: "All Items", image: .init(systemName: "square.grid.2x2")),
        .favorites: DisplayRepresentation(title: "Favorites", image: .init(systemName: "star")),
        .links: DisplayRepresentation(title: "Links", image: .init(systemName: "link")),
        .images: DisplayRepresentation(title: "Images", image: .init(systemName: "photo")),
        .snippets: DisplayRepresentation(title: "Snippets", image: .init(systemName: "text.quote")),
        .forgotten: DisplayRepresentation(title: "Forgotten", image: .init(systemName: "clock.arrow.circlepath")),
        .recentlyDeleted: DisplayRepresentation(title: "Recently Deleted", image: .init(systemName: "trash"))
    ]

    var destination: LibraryDestination {
        switch self {
        case .allItems: .allItems
        case .favorites: .favorites
        case .links: .links
        case .images: .images
        case .snippets: .snippets
        case .forgotten: .forgotten
        case .recentlyDeleted: .recentlyDeleted
        }
    }
}
