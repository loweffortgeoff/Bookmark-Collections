import PhotosUI
import SwiftData
import SwiftUI

/// The Files and Photos pickers of the library, moved out of
/// `LibraryRootView`. `target` is the collection captured when a picker
/// opened, since the destination can change before it returns (spec §5.2).
///
/// Uses two separate static `.photosPicker` modifiers (`.images` and
/// `.screenshots`) rather than mutating `matching:` dynamically on one
/// modifier; a single dynamic modifier showed "No Photos" for screenshots on
/// physical iOS 27.4 while two static modifiers filter screenshots reliably.
struct ImageImportPickers: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Binding var isAddingImages: Bool
    let fileImportTarget: BookmarkCollection?
    @Binding var photoPresentation: ImagePickerPresentation
    /// Runs a throwing import and shows its error, or the paywall at the limit.
    let perform: (() throws -> Void) -> Void
    let onSummary: (ImportSummary, Int) -> Void
    let onError: (String) -> Void
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var screenshotSelection: [PhotosPickerItem] = []

    private var isAddingPhotos: Binding<Bool> {
        Binding(
            get: { photoPresentation.activePicker == .photos },
            set: { if !$0 { photoPresentation.dismiss(.photos) } }
        )
    }

    private var isAddingScreenshots: Binding<Bool> {
        Binding(
            get: { photoPresentation.activePicker == .screenshots },
            set: { if !$0 { photoPresentation.dismiss(.screenshots) } }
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
                            .importImages(at: urls, into: fileImportTarget)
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
                matching: .images
            )
            .photosPicker(
                isPresented: isAddingScreenshots,
                selection: $screenshotSelection,
                maxSelectionCount: nil,
                matching: .screenshots
            )
            .onChange(of: photoSelection) { _, selection in
                guard !selection.isEmpty else { return }
                // Cleared so picking the same photos again still fires.
                photoSelection = []
                importPhotos(selection)
            }
            .onChange(of: screenshotSelection) { _, selection in
                guard !selection.isEmpty else { return }
                screenshotSelection = []
                importPhotos(selection)
            }
    }

    private func importPhotos(_ selection: [PhotosPickerItem]) {
        let target = photoPresentation.targetCollection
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
