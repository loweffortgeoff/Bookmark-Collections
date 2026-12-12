import Foundation

/// Presentation layout for the library detail pane (spec §7).
/// Stored as a single global preference across all destinations.
enum LibraryViewMode: String, CaseIterable, Identifiable {
    case grid
    case list

    static let storageKey = "libraryViewMode"

    var id: Self { self }

    var title: String {
        switch self {
        case .grid: "Grid"
        case .list: "List"
        }
    }

    var systemImage: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .list: "list.bullet"
        }
    }
}
