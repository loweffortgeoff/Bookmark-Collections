import PhotosUI
import SwiftData
import SwiftUI

/// The Files and Photos pickers of the library, moved out of
/// `LibraryRootView`. `target` is the collection captured when a picker
/// opened, since the destination can change before it returns (spec §5.2).
struct ImageImportPickers: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Binding var isAddingImages: Bool
    @Binding var photoPicker: ImageLibraryPicker?
    let target: BookmarkCollection?
    /// Runs a throwing import and shows its error, or the paywall at the limit.
    let perform: (() throws -> Void) -> Void
    let onSummary: (ImportSummary, Int) -> Void
    let onError: (String) -> Void
    @State private var photoSelection: [PhotosPickerItem] = []

    private var isAddingPhotos: Binding<Bool> {
        Binding(
            get: { photoPicker != nil },
            set: { if !$0 { photoPicker = nil } }
        )
    }

    func body(content: Content) -> some View {
        content
            .fileImporter(
                isPresented: $isAddingImages,
                allowedContentTypes: [.image],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case let .success(urls):
                    perform {
                        let summary = try ImageImportService(context: modelContext)
                            .importImages(at: urls, into: target)
                        onSummary(summary, urls.count)
                    }
                case let .failure(error):
                    onError(error.localizedDescription)
                }
            }
            .photosPicker(
                isPresented: isAddingPhotos,
                selection: $photoSelection,
                maxSelectionCount: nil,
                // Set together with the presentation flag, so the filter is
                // in place before the picker shows.
                matching: (photoPicker ?? .photos).filter
            )
            .onChange(of: photoSelection) { _, selection in
                guard !selection.isEmpty else { return }
                // Cleared so picking the same photos again still fires.
                photoSelection = []
                let target = target
                Task {
                    let summary = await ImageImportService(context: modelContext).importItems(
                        count: selection.count,
                        into: target
                    ) { index in
                        await PhotoItemLoader.item(from: selection[index], index: index)
                    }
                    onSummary(summary, selection.count)
                }
            }
    }
}
