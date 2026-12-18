import AppIntents
import SwiftUI
import WidgetKit
import ImageIO

extension TuckSource: AppEnum {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Source")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .recent: "Recently Added", .favorites: "Favorites", .collection: "Collection", .forgotten: "Forgotten"
    ]
}

struct TuckFolder: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Collection")
    static let defaultQuery = FolderQuery()
    let id: UUID
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct FolderQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [TuckFolder] {
        let folders = MyTucksCache.read()?.collections
        // Retain deleted IDs so WidgetKit cannot substitute a different folder.
        return identifiers.map {
            TuckFolder(id: $0, name: folders?[$0]?.name ?? String(localized: "Unavailable collection"))
        }
    }

    func suggestedEntities() async throws -> [TuckFolder] {
        (MyTucksCache.read()?.collections ?? [:]).map { TuckFolder(id: $0.key, name: $0.value.name) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct MyTucksConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "My Tucks"
    static let description = IntentDescription("Turning on Show Previews makes titles and images visible to anyone who can see your widget.")

    @Parameter(title: "Source", default: .recent) var source: TuckSource
    @Parameter(title: "Collection") var folder: TuckFolder?
    @Parameter(title: "Show Previews", default: false) var previews: Bool

    static var parameterSummary: some ParameterSummary {
        When(\.$source, .equalTo, TuckSource.collection) {
            Summary {
                \.$source
                \.$folder
                \.$previews
            }
        } otherwise: {
            Summary {
                \.$source
                \.$previews
            }
        }
    }
}

struct MyTucksEntry: TimelineEntry {
    let date = Date()
    let source: TuckSource
    let rows: [MyTucksCache.Row]
    var message: LocalizedStringKey?
    var backgroundRoute: TuckedRoute = .openLibrary
}

struct MyTucksProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> MyTucksEntry {
        let names = ["Coastal walks", "Wildflowers", "Weekend ideas", "Garden plans", "City guides", "Recipes"]
        return MyTucksEntry(source: .recent, rows: names.prefix(limit(context)).enumerated().map {
            MyTucksCache.Row(id: UUID(), kind: ["link", "image", "text"][$0.offset % 3], title: $0.element)
        })
    }

    private func limit(_ context: Context) -> Int {
        context.family == .systemSmall ? 1 : context.family == .systemMedium ? 3 : 6
    }

    func snapshot(for configuration: MyTucksConfiguration, in context: Context) async -> MyTucksEntry {
        if context.isPreview { return placeholder(in: context) }
        guard let cache = MyTucksCache.read() else {
            return MyTucksEntry(source: configuration.source, rows: [], message: "Open Tucked to refresh")
        }
        guard let rows = cache.rows(configuration.source, configuration.folder?.id,
                                    limit: limit(context), previews: configuration.previews) else {
            return MyTucksEntry(source: .collection, rows: [], message: "Edit widget to choose a collection")
        }
        let route: TuckedRoute = switch configuration.source {
        case .recent: .recent
        case .favorites: .favorites
        case .forgotten: .forgotten
        case .collection: configuration.folder.map { .collection($0.id) } ?? .openLibrary
        }
        return MyTucksEntry(source: configuration.source, rows: rows,
                            message: rows.isEmpty ? "No items yet. Open in Tucked" : nil, backgroundRoute: route)
    }

    func timeline(for configuration: MyTucksConfiguration, in context: Context) async -> Timeline<MyTucksEntry> {
        // The app reevaluates Forgotten on activation. A reread cannot age an app-owned snapshot.
        Timeline(entries: [await snapshot(for: configuration, in: context)], policy: .never)
    }
}

struct MyTucksView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MyTucksEntry

    private var heading: LocalizedStringKey {
        switch entry.source {
        case .recent: "Recently Added"
        case .favorites: "Favorites"
        case .forgotten: "Forgotten"
        case .collection: "Collection"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(heading).font(.caption.bold()).foregroundStyle(.secondary).lineLimit(1)
            if let message = entry.message {
                Text(message).font(.callout).frame(maxHeight: .infinity)
            } else if family == .systemSmall, let row = entry.rows.first {
                VStack(alignment: .leading, spacing: 5) {
                    icon(row, size: 48)
                    label(row, position: 1).lineLimit(2)
                }
                .frame(maxHeight: .infinity)
                .accessibilityElement(children: .combine)
            } else {
                ForEach(Array(entry.rows.enumerated()), id: \.element.id) { index, row in
                    Link(destination: TuckedRoute.bookmark(row.id).url) {
                        HStack {
                            icon(row, size: family == .systemLarge ? 38 : 26)
                            label(row, position: index + 1).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.background, for: .widget)
        .widgetURL(family == .systemSmall && !entry.rows.isEmpty
                   ? entry.rows.first.map { TuckedRoute.bookmark($0.id).url } : entry.backgroundRoute.url)
    }

    @ViewBuilder
    private func label(_ row: MyTucksCache.Row, position: Int) -> some View {
        if let title = row.title, !title.isEmpty {
            Text(verbatim: title).privacySensitive()
        } else {
            switch row.kind {
            case "image": Text("Image \(position)")
            case "text": Text("Snippet \(position)")
            default: Text("Link \(position)")
            }
        }
    }

    @ViewBuilder
    private func icon(_ row: MyTucksCache.Row, size: CGFloat) -> some View {
        Group {
            if let data = row.thumbnail, let source = CGImageSourceCreateWithData(data as CFData, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                Image(decorative: image, scale: 1).resizable().scaledToFill().privacySensitive()
            } else {
                Image(systemName: row.kind == "image" ? "photo" : row.kind == "text" ? "text.quote" : "link")
                    .font(.system(size: size * 0.55)).widgetAccentable()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}

struct MyTucksWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: MyTucksCache.kind, intent: MyTucksConfiguration.self,
                               provider: MyTucksProvider()) { entry in
            MyTucksView(entry: entry)
        }
        .configurationDisplayName("My Tucks")
        .description("Open saved items. Show Previews reveals titles and images on your widget.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
