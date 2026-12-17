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
