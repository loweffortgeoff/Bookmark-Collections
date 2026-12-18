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

/// Temporary device diagnostic to compare raw UIKit `PHPickerViewController`
/// against SwiftUI's `.photosPicker` on iOS 27.4. Remove once the iPhone 17 Pro
/// check is complete.
enum UIKitPhotoPickerDiagnostic: String, Identifiable {
    case screenshots
    case notScreenshots

    var id: String { rawValue }

    var filter: PHPickerFilter {
        switch self {
        case .screenshots: .screenshots
        case .notScreenshots: .not(.screenshots)
        }
    }
}
