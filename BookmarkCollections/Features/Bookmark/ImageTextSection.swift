import SwiftUI

/// Displays on-device recognized text and any detected HTTP/HTTPS links inside
/// `BookmarkInfoView` for image bookmarks. Hidden when no text is present.
struct ImageTextSection: View {
    let text: String
    let onSaveLink: (String) -> Void

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var links: [String] {
        ImageTextRecognizer.webLinks(in: trimmedText)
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
                        VStack(alignment: .leading, spacing: 6) {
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
                            .accessibilityIdentifier("info.imageLink.\(index)")
                            .accessibilityHint(link)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}
