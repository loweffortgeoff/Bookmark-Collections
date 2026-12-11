import PhotosUI
import SwiftUI

/// Turns a Photos picker selection into import items. App-only: the Share
/// extension must not link PhotosUI.
enum PhotoItemLoader {
    /// Photos items have no useful file name, so the title is nil and the
    /// repository's fallback title applies.
    static func items(from selection: [PhotosPickerItem]) async -> [ImageImportItem] {
        var items: [ImageImportItem] = []
        for (index, photo) in selection.enumerated() {
            let data = try? await photo.loadTransferable(type: Data.self)
            items.append(ImageImportItem(data: data ?? nil, title: nil, label: "Photo \(index + 1)"))
        }
        return items
    }
}
