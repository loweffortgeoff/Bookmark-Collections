import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Shared visual tokens for Tucked's brand palette and elevated card surfaces.
enum TuckedTheme {
    /// Indigo-violet accent pulled from the Tucked app icon.
    static let accent = Color("AccentColor")

    /// Warm star gold for Favorite badges.
    static func favoriteGold(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 0.82, blue: 0.28)
            : Color(red: 0.88, green: 0.60, blue: 0.02)
    }

    /// Subtle grouped canvas behind the library grid so cards lift cleanly.
    static var canvasBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    /// Crisp elevated card surface for Light and Dark modes.
    static func cardBackground(_ colorScheme: ColorScheme) -> Color {
        #if os(macOS)
        colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor)
            : Color(nsColor: .controlBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    /// Hairline stroke that defines card edges cleanly on both light and dark canvases.
    static func cardBorder(_ colorScheme: ColorScheme) -> Color {
        Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08)
    }

    /// Soft ambient shadow under elevated cards.
    static func cardShadow(_ colorScheme: ColorScheme) -> Color {
        Color.black.opacity(colorScheme == .dark ? 0.24 : 0.06)
    }

    /// Deeper shadow for a card lifted under the pointer.
    static func cardHoverShadow(_ colorScheme: ColorScheme) -> Color {
        Color.black.opacity(colorScheme == .dark ? 0.36 : 0.12)
    }

    /// Subtle warm paper-tinted surface for saved text snippets.
    static func snippetBackground(_ colorScheme: ColorScheme) -> LinearGradient {
        let colors: [Color] = colorScheme == .dark
            ? [
                Color(red: 0.18, green: 0.17, blue: 0.23),
                Color(red: 0.15, green: 0.14, blue: 0.19)
            ]
            : [
                Color(red: 0.985, green: 0.975, blue: 0.955),
                Color(red: 0.96, green: 0.95, blue: 0.985)
            ]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Deterministic soft gradient for links without a preview image, harmonized
    /// with Tucked's indigo, coral, and gold icon palette.
    static func placeholderGradient(for seed: String, colorScheme: ColorScheme) -> LinearGradient {
        let palettes: [(light: (Color, Color), dark: (Color, Color))] = [
            // Indigo-lavender
            (
                light: (Color(red: 0.92, green: 0.91, blue: 0.99), Color(red: 0.85, green: 0.83, blue: 0.98)),
                dark: (Color(red: 0.20, green: 0.17, blue: 0.34), Color(red: 0.14, green: 0.12, blue: 0.25))
            ),
            // Warm coral-peach
            (
                light: (Color(red: 0.99, green: 0.92, blue: 0.90), Color(red: 0.98, green: 0.86, blue: 0.84)),
                dark: (Color(red: 0.32, green: 0.18, blue: 0.19), Color(red: 0.22, green: 0.13, blue: 0.15))
            ),
            // Soft amber-gold
            (
                light: (Color(red: 0.99, green: 0.95, blue: 0.87), Color(red: 0.97, green: 0.90, blue: 0.78)),
                dark: (Color(red: 0.29, green: 0.23, blue: 0.13), Color(red: 0.20, green: 0.16, blue: 0.10))
            ),
            // Muted teal-sky
            (
                light: (Color(red: 0.89, green: 0.95, blue: 0.97), Color(red: 0.82, green: 0.91, blue: 0.95)),
                dark: (Color(red: 0.13, green: 0.23, blue: 0.28), Color(red: 0.10, green: 0.17, blue: 0.22))
            ),
            // Soft sage
            (
                light: (Color(red: 0.90, green: 0.96, blue: 0.92), Color(red: 0.83, green: 0.92, blue: 0.86)),
                dark: (Color(red: 0.14, green: 0.24, blue: 0.19), Color(red: 0.10, green: 0.18, blue: 0.14))
            ),
            // Dusk plum
            (
                light: (Color(red: 0.95, green: 0.91, blue: 0.97), Color(red: 0.90, green: 0.84, blue: 0.95)),
                dark: (Color(red: 0.25, green: 0.16, blue: 0.29), Color(red: 0.18, green: 0.12, blue: 0.22))
            )
        ]

        let index = stableIndex(for: seed, count: palettes.count)
        let pair = colorScheme == .dark ? palettes[index].dark : palettes[index].light
        return LinearGradient(colors: [pair.0, pair.1], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func stableIndex(for string: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var hash: UInt64 = 5381
        for byte in string.lowercased().utf8 {
            hash = ((hash &<< 5) &+ hash) &+ UInt64(byte)
        }
        return Int(hash % UInt64(count))
    }
}
