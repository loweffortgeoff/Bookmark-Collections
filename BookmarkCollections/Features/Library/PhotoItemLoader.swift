import PhotosUI
import SwiftUI

/// Turns a Photos picker item into an import item. App-only: the Share
/// extension must not link PhotosUI.
enum PhotoItemLoader {
    /// Photos items have no useful file name, so the title is nil and the
    /// repository's fallback title applies.
    static func item(from photo: PhotosPickerItem, index: Int) async -> ImageImportItem {
        let data = try? await photo.loadTransferable(type: Data.self)
        return ImageImportItem(data: data, title: nil, label: "Photo \(index + 1)")
    }
}
