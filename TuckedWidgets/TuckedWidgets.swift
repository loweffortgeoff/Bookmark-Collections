import SwiftUI
import WidgetKit

struct QuickTuckEntry: TimelineEntry {
    let date: Date
}

struct QuickTuckProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickTuckEntry {
        QuickTuckEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickTuckEntry) -> Void) {
        completion(QuickTuckEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickTuckEntry>) -> Void) {
        completion(Timeline(entries: [QuickTuckEntry(date: .now)], policy: .never))
    }
}

struct QuickTuckView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        QuickTuckLayout(medium: family == .systemMedium, fullColor: renderingMode == .fullColor)
            .widgetURL(TuckedRoute.openLibrary.url)
    }
}

struct QuickTuckLayout: View {
    let medium: Bool
    let fullColor: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    // Leave room for the full Screenshots label on compact medium widgets.
    @ScaledMetric(relativeTo: .subheadline) private var labelSize: CGFloat = 14

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                capture(.addLink, surface: .irisPool)
                capture(.addPhotos, surface: .reefLight)
            }
            HStack(spacing: 5) {
                capture(.addScreenshots, surface: .indigoHour)
                capture(.newSnippet, surface: .fujiMorning)
            }
            if medium {
                search
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, medium ? 11 : 12)
    }

    private func capture(_ target: TuckedControlTarget, surface: TuckedTheme.Surface) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Link(destination: target.route.url) {
            HStack(spacing: 5) {
                symbol(target)
                    .foregroundStyle(symbolColor)
                    .widgetAccentable()
                if medium {
                    Text(target.quickTuckLabel)
                        .font(.system(size: min(labelSize, 16), weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
            }
            .padding(.horizontal, medium ? 6 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: medium ? .leading : .center)
            .background {
                if fullColor && contrast == .standard {
                    shape.fill(surface.gradient(scheme, contrast: contrast))
                } else {
                    shape.fill(Color.primary.opacity(0.10))
                }
            }
            .contentShape(shape)
        }
        .accessibilityLabel(Text(target.accessibilityLabel))
    }

    private func symbol(_ target: TuckedControlTarget) -> some View {
        let side: CGFloat = medium ? 22 : 29
        return Image(systemName: target == .addPhotos ? "photo.fill" : target.symbol)
            .resizable()
            .scaledToFit()
            .frame(width: side, height: side)
            .overlay {
                if target == .addScreenshots {
                    Image(systemName: "iphone")
                        .resizable()
                        .scaledToFit()
                        .frame(height: side * 0.66)
                }
            }
            .fontWeight(.semibold)
            .accessibilityHidden(true)
    }

    private var search: some View {
        let target = TuckedControlTarget.search
        return Link(destination: target.route.url) {
            HStack(spacing: 6) {
                Image(systemName: target.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(symbolColor)
                    .widgetAccentable()
                Text(target.quickTuckLabel)
                    .font(.system(size: min(labelSize, 16), weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(fullColor && contrast == .standard ? Color.secondary : Color.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(Color.primary.opacity(0.06), in: Capsule())
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(target.accessibilityLabel))
    }

    private var symbolColor: Color {
        guard fullColor && contrast == .standard else { return .primary }
        return scheme == .dark ? Color(red: 0.81, green: 0.77, blue: 1) : TuckedTheme.accent
    }
}

struct QuickTuckWidget: Widget {
    static let kind = TuckedIdentity.appID + ".QuickTuck"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: QuickTuckProvider()) { _ in
            QuickTuckView()
                .containerBackground(.background, for: .widget)
        }
        .contentMarginsDisabled()
        .configurationDisplayName("Quick Tuck")
        .description("Add a link, photo, screenshot, or snippet, or search Tucked.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    QuickTuckWidget()
} timeline: {
    QuickTuckEntry(date: .now)
}

#Preview(as: .systemMedium) {
    QuickTuckWidget()
} timeline: {
    QuickTuckEntry(date: .now)
}
