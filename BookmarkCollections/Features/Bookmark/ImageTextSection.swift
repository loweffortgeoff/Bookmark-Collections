import SwiftUI

/// Displays on-device recognized text and any detected HTTP/HTTPS links inside
/// `BookmarkInfoView` for image bookmarks. Hidden when no text is present.
struct ImageTextSection: View {
    private let trimmedText: String
    private let links: [String]
    private let onSaveLink: (String) -> Void

    init(text: String, onSaveLink: @escaping (String) -> Void) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.trimmedText = trimmed
        self.links = ImageTextRecognizer.webLinks(in: trimmed)
        self.onSaveLink = onSaveLink
    }

    var body: some View {
        if !trimmedText.isEmpty {
            Section("Text in Image") {
                Text(trimmedText)
                    .font(.callout)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("info.imageText")
                Button("Copy Text", systemImage: "doc.on.doc") {
                    SnippetPasteboard.copy(trimmedText)
                }
                .accessibilityIdentifier("info.copyImageText")
            }
            if !links.isEmpty {
                Section("Links in Image") {
                    ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(link)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            Button("Save as Link", systemImage: "plus.circle") {
                                onSaveLink(link)
                            }
                            .buttonStyle(.borderless)
                            .multilineTextAlignment(.leading)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                            .accessibilityIdentifier("info.imageLink.\(index)")
                            .accessibilityValue(link)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}
