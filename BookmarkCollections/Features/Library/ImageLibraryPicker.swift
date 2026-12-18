import Foundation
import PhotosUI

/// Which system Photos picker Add Photos… or Add Screenshots… opens.
/// The system decides which assets count as screenshots (spec §3).
enum ImageLibraryPicker: Equatable {
    case photos
    case screenshots

    var filter: PHPickerFilter {
        switch self {
        case .photos: .images
        case .screenshots: .screenshots
        }
    }
}

/// Tracks the active Photos/Screenshots picker and the collection snapshotted
/// when it opened (spec §3). Dismissing clears `activePicker` immediately so
/// request blocking ends, while leaving `targetCollection` intact for the
/// selection callback that may arrive on the next tick.
struct ImagePickerPresentation {
    private(set) var activePicker: ImageLibraryPicker?
    private(set) var targetCollection: BookmarkCollection?

    var isPresented: Bool { activePicker != nil }

    mutating func present(
        _ picker: ImageLibraryPicker,
        destination: LibraryDestination?,
        collections: [BookmarkCollection]
    ) {
        targetCollection = Self.targetCollection(for: destination, in: collections)
        activePicker = picker
    }

    mutating func dismiss(_ picker: ImageLibraryPicker) {
        if activePicker == picker {
            activePicker = nil
        }
    }

    /// New images and clipboard items go into the open collection, and into
    /// no collection from any other destination (the F22 rule).
    static func targetCollection(
        for destination: LibraryDestination?,
        in collections: [BookmarkCollection]
    ) -> BookmarkCollection? {
        guard case let .collection(id) = destination else { return nil }
        return collections.first { $0.id == id }
    }
}
