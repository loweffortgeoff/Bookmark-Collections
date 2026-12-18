import SwiftUI
import WidgetKit

// Chapter 1 routing spike: a temporary probe widget, not the shipping
// Quick Tuck layout. It proves URL delivery, per-target hit areas and the
// bookmark ID route. The ids are the `-ui-testing` seed's fixed image and
// snippet, plus one id that never exists.

struct RouteProbeEntry: TimelineEntry {
    let date: Date
}

struct RouteProbeProvider: TimelineProvider {
    func placeholder(in context: Context) -> RouteProbeEntry { RouteProbeEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (RouteProbeEntry) -> Void) {
        completion(RouteProbeEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RouteProbeEntry>) -> Void) {
        completion(Timeline(entries: [RouteProbeEntry(date: .now)], policy: .never))
    }
}

enum RouteProbeTarget: CaseIterable {
    case search, image, snippet, missing

    var title: LocalizedStringKey {
        switch self {
        case .search: "Search"
        case .image: "Image"
        case .snippet: "Snippet"
        case .missing: "Missing"
        }
    }

    var symbol: String {
        switch self {
        case .search: "magnifyingglass"
        case .image: "photo"
        case .snippet: "text.quote"
        case .missing: "questionmark.square.dashed"
        }
    }

    var route: TuckedRoute {
        switch self {
        case .search: .action(.search)
        case .image: .bookmark(UUID(uuidString: "11111111-1111-1111-1111-111111111111")!)
        case .snippet: .bookmark(UUID(uuidString: "22222222-2222-2222-2222-222222222222")!)
        case .missing: .bookmark(UUID(uuidString: "99999999-9999-9999-9999-999999999999")!)
        }
    }
}

struct RouteProbeView: View {
    @Environment(\.widgetFamily) private var family

    private var targets: [RouteProbeTarget] {
        family == .systemSmall ? [.search, .image] : RouteProbeTarget.allCases
    }

    var body: some View {
        VStack(spacing: 6) {
            ForEach(targets, id: \.self) { target in
                Link(destination: target.route.url) {
                    Label(target.title, systemImage: target.symbol)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        // A tap outside the links opens Search.
        .widgetURL(TuckedRoute.action(.search).url)
    }
}

struct RouteProbeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.loweffortapps.BookmarkCollections.RouteProbe", provider: RouteProbeProvider()) { _ in
            RouteProbeView()
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Route Probe")
        .description("Development probe for widget routing.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
