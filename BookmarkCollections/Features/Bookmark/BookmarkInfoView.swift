import SwiftData
import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct BookmarkInfoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query(sort: \BookmarkCollection.sortPosition) private var collections: [BookmarkCollection]

    let bookmark: Bookmark
    var onSaveLink: (String) -> Void = { _ in }
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                // Same cached thumbnail as the card. Snippets have no image,
                // and a link without a preview skips the row entirely.
                if bookmark.kind != .text && bookmark.previewImageData != nil {
                    Section {
                        Color.clear
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .overlay { PreviewThumbnail(bookmark: bookmark) { EmptyView() } }
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .listRowInsets(EdgeInsets())
                            .accessibilityHidden(true)
                    }
                }
                if bookmark.kind == .link {
                    Section {
                        Button {
                            guard let url = URL(string: bookmark.urlString) else { return }
                            do {
                                try BookmarkRepository(context: modelContext).markOpened(bookmark)
                                openURL(url)
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        } label: {
                            Text(bookmark.urlString)
                                .font(.callout)
                                .foregroundStyle(.tint)
                                .multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Open link")
                        Button("Copy URL", systemImage: "doc.on.doc", action: copyURL)
                    }
                }
                Section {
                    Text(bookmark.title.isEmpty ? bookmark.domain : bookmark.title)
                        .font(.headline)
                }
                Section("Organization") {
                    CollectionChipPicker(collections: collections, selection: collectionSelection)
                    // Not LabeledContent: on iOS it merges the row label into
                    // the button, and VoiceOver reads "Favorite, Favorite".
                    HStack {
                        Text("Favorite")
                            .accessibilityHidden(true)
                        Spacer()
                        FavoriteStarButton(isFavorite: favoriteSelection)
                    }
                }
                if bookmark.kind == .image, let recognizedText = bookmark.recognizedText {
                    ImageTextSection(text: recognizedText, onSaveLink: onSaveLink)
                }
                Section("Details") {
                    LabeledContent("Added", value: bookmark.createdAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Modified", value: bookmark.modifiedAt.formatted(date: .abbreviated, time: .shortened))
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Info")
            .accessibilityIdentifier("bookmarkInfo")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 440)
        #endif
    }

    private var collectionSelection: Binding<UUID?> {
        Binding(
            get: { bookmark.collection?.id },
            set: { id in
                perform {
                    try BookmarkRepository(context: modelContext)
                        .move(bookmark, to: collections.first(where: { $0.id == id }))
                }
            }
        )
    }

    private var favoriteSelection: Binding<Bool> {
        Binding(
            get: { bookmark.isFavorite },
            set: { favorite in
                perform {
                    try BookmarkRepository(context: modelContext).setFavorite(bookmark, to: favorite)
                }
            }
        )
    }

    private func copyURL() {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(bookmark.urlString, forType: .string)
        #else
        UIPasteboard.general.string = bookmark.urlString
        #endif
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
