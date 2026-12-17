import AppIntents
import SwiftUI
import WidgetKit

/// Search control (iOS 18+, macOS 26+). Runs `OpenTuckedIntent`, which
/// asks for device authentication when locked.
@available(iOS 18.0, macOS 26.0, *)
struct SearchControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.loweffortapps.BookmarkCollections.Search") {
            ControlWidgetButton(action: OpenTuckedIntent(target: .search)) {
                Label("Search Tucked", systemImage: "magnifyingglass")
            }
        }
        .displayName("Search Tucked")
        .description("Opens Tucked ready to search.")
    }
}
