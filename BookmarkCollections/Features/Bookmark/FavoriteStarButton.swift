import SwiftUI

/// Animated star toggle button for Favorite state in the Info sheet.
struct FavoriteStarButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isFavorite: Bool

    private var gold: Color {
        TuckedTheme.favoriteGold(colorScheme)
    }

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
                isFavorite.toggle()
            }
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isFavorite ? gold : Color.secondary)
                .symbolEffect(.bounce, value: isFavorite)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(
                            isFavorite
                                ? gold.opacity(colorScheme == .dark ? 0.20 : 0.14)
                                : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
                        )
                )
                .overlay {
                    Circle()
                        .strokeBorder(
                            isFavorite
                                ? gold.opacity(colorScheme == .dark ? 0.45 : 0.35)
                                : Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.09),
                            lineWidth: 0.75
                        )
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Favorite")
        .accessibilityValue(isFavorite ? "On" : "Off")
        .accessibilityHint(isFavorite ? "Removes from Favorites" : "Adds to Favorites")
        .accessibilityAddTraits(isFavorite ? .isSelected : [])
        .accessibilityIdentifier("info.favoriteButton")
    }
}
