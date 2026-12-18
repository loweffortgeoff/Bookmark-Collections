import PhotosUI
import SwiftData
import SwiftUI
#if os(iOS)
import UIKit
import UniformTypeIdentifiers
#endif

/// The Files and Photos pickers of the library, moved out of
/// `LibraryRootView`. `target` is the collection captured when a picker
/// opened, since the destination can change before it returns (spec §5.2).
///
/// Uses two separate static `.photosPicker` modifiers (`.images` and
/// `.screenshots`) rather than mutating `matching:` dynamically on one
/// modifier, avoiding any SwiftUI filter-caching quirk between presentations.
struct ImageImportPickers: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Binding var isAddingImages: Bool
    @Binding var photoPicker: ImageLibraryPicker?
    #if os(iOS)
    @Binding var uikitDiagnostic: UIKitPhotoPickerDiagnostic?
    #endif
    let target: BookmarkCollection?
    /// Runs a throwing import and shows its error, or the paywall at the limit.
    let perform: (() throws -> Void) -> Void
    let onSummary: (ImportSummary, Int) -> Void
    let onError: (String) -> Void
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var screenshotSelection: [PhotosPickerItem] = []

    private var isAddingPhotos: Binding<Bool> {
        Binding(
            get: { photoPicker == .photos },
            set: { if !$0, photoPicker == .photos { photoPicker = nil } }
        )
    }

    private var isAddingScreenshots: Binding<Bool> {
        Binding(
            get: { photoPicker == .screenshots },
            set: { if !$0, photoPicker == .screenshots { photoPicker = nil } }
        )
    }

    func body(content: Content) -> some View {
        let base = content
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

        #if os(iOS)
        base.sheet(item: $uikitDiagnostic) { diagnostic in
            UIKitPhotoPickerSheet(diagnostic: diagnostic) { results in
                uikitDiagnostic = nil
                guard diagnostic == .screenshots, !results.isEmpty else { return }
                importUIKitResults(results)
            }
        }
        #else
        base
        #endif
    }

    private func importPhotos(_ selection: [PhotosPickerItem]) {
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

    #if os(iOS)
    private func importUIKitResults(_ results: [PHPickerResult]) {
        let target = target
        let providers = results.map(\.itemProvider)
        Task {
            let summary = await ImageImportService(context: modelContext).importItems(
                count: providers.count,
                into: target
            ) { index in
                let data = await Self.loadImageData(from: providers[index])
                return ImageImportItem(data: data, title: nil, label: "Screenshot \(index + 1)")
            }
            onSummary(summary, providers.count)
        }
    }

    private static func loadImageData(from provider: NSItemProvider) async -> Data? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }
    #endif
}

#if os(iOS)
private struct UIKitPhotoPickerSheet: UIViewControllerRepresentable {
    let diagnostic: UIKitPhotoPickerDiagnostic
    let onFinish: ([PHPickerResult]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.selectionLimit = 0
        configuration.filter = diagnostic.filter
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onFinish: ([PHPickerResult]) -> Void

        init(onFinish: @escaping ([PHPickerResult]) -> Void) {
            self.onFinish = onFinish
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            onFinish(results)
        }
    }
}
#endif
