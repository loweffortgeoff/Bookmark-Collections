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

    // Opaque sRGB stops from the December 26 spec. Tide and Terrain credits
    // and notices are bundled in TideAndTerrain.txt. Indigo Hour and Fuji
    // Morning are adapted from Damir Sokolovsky (@heydamir).
    enum Surface: Int {
        case irisPool, reefLight, indigoHour, fujiMorning

        static func link(_ domain: String) -> Self {
            Self(rawValue: TuckedTheme.stableIndex(for: domain, count: 3)) ?? .irisPool
        }

        func gradient(_ scheme: ColorScheme, contrast: ColorSchemeContrast) -> LinearGradient {
            let dark = scheme == .dark
            let stops: [Int]
            let amount: Double
            switch self {
            case .irisPool:
                stops = [0x7871D5, 0x86B9E3, 0xE6F1F1]
                amount = dark ? 0.24 : 0.38
            case .reefLight:
                stops = [0x488E9E, 0x78CEA3, 0xFDFECC]
                amount = dark ? 0.22 : 0.34
            case .indigoHour:
                stops = [0x826897, 0xDBA29E, 0xF4C99E]
                amount = dark ? 0.25 : 0.40
            case .fujiMorning:
                stops = [0xF4EAE2, 0xECC8B8, 0xC0B7BE]
                amount = dark ? 0.08 : 0.36
            }
            let colors = stops.map { rgb -> Color in
                if contrast == .increased { return TuckedTheme.cardBackground(scheme) }
                func channel(_ shift: Int) -> Double {
                    let base = dark ? (shift == 0 ? 27.0 : 21.0) : 255.0
                    return (base * (1 - amount) + Double((rgb >> shift) & 255) * amount) / 255
                }
                return Color(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
            }
            return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
        }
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
