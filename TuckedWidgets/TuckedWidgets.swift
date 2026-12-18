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

    private let topRow: [TuckedControlTarget] = [.addLink, .addPhotos]
    private let bottomRow: [TuckedControlTarget] = [.addScreenshots, .newSnippet]

    var body: some View {
        VStack(spacing: 8) {
            actionRow(topRow)
            actionRow(bottomRow)
            if family == .systemMedium {
                actionTile(.search, showLabel: true)
            }
        }
        // Tapping outside any action tile opens (or reopens on Mac) Tucked's
        // library without starting a capture action or dismissing open sheets.
        .widgetURL(TuckedRoute.openLibrary.url)
    }

    private func actionRow(_ targets: [TuckedControlTarget]) -> some View {
        HStack(spacing: 8) {
            ForEach(targets, id: \.self) { target in
                actionTile(target, showLabel: family == .systemMedium)
            }
        }
    }

    private func actionTile(_ target: TuckedControlTarget, showLabel: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Link(destination: target.route.url) {
            Group {
                if showLabel {
                    HStack(spacing: 6) {
                        Image(systemName: target.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(symbolColor)
                            .widgetAccentable()
                        Text(target.quickTuckLabel)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                } else {
                    Image(systemName: target.symbol)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(symbolColor)
                        .widgetAccentable()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(tileBackground, in: shape)
            .contentShape(shape)
        }
        .accessibilityLabel(Text(target.accessibilityLabel))
    }

    private var symbolColor: Color {
        renderingMode == .fullColor ? Color("AccentColor") : .primary
    }

    private var tileBackground: Color {
        renderingMode == .fullColor ? Color.primary.opacity(0.06) : Color.primary.opacity(0.12)
    }
}

struct QuickTuckWidget: Widget {
    static let kind = "com.loweffortapps.BookmarkCollections.QuickTuck"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: QuickTuckProvider()) { _ in
            QuickTuckView()
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Quick Tuck")
        .description("Add a link, photo, screenshot, or snippet, or search Tucked.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
