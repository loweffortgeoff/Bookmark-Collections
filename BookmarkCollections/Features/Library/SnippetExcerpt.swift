import SwiftUI

/// A snippet has no preview art, so its card presents the excerpt on a warm,
/// editorial quote surface.
struct SnippetExcerpt: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            TuckedTheme.snippetBackground(colorScheme)

            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: "quote.opening")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(TuckedTheme.accent.opacity(colorScheme == .dark ? 0.70 : 0.55))

                Text(text)
                    .font(.system(.callout, design: .serif))
                    .foregroundStyle(.primary.opacity(0.88))
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
        }
        .accessibilityHidden(true)
    }
}
