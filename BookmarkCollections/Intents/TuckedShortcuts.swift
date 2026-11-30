import AppIntents

/// Tucked's 8 default Siri and Spotlight phrases (product spec §4). Phrase
/// text is frozen once shipped.
///
/// The six result-card phrases point at the iOS 26 / macOS 26 intents, whose
/// card rows are tappable. The builder has no `else` and rejects
/// `#unavailable`, and the 10-shortcut limit counts every branch, so the
/// `…LegacyIntent` twins cannot get the same phrases on earlier systems.
/// There they are Shortcuts actions only. See ReadIntents.swift.
struct TuckedShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SaveLinkIntent(),
            phrases: ["Save a link in \(.applicationName)"],
            shortTitle: "Save Link",
            systemImageName: "link.badge.plus"
        )
        AppShortcut(
            intent: SaveSnippetIntent(),
            phrases: ["Save a snippet in \(.applicationName)"],
            shortTitle: "Save Snippet",
            systemImageName: "text.quote"
        )
        if #available(iOS 26.0, macOS 26.0, *) {
            AppShortcut(
                intent: FindBookmarksIntent(),
                phrases: ["Find bookmarks in \(.applicationName)"],
                shortTitle: "Find Bookmarks",
                systemImageName: "magnifyingglass"
            )
            AppShortcut(
                intent: RecentBookmarksIntent(),
                phrases: ["Show my recent bookmarks in \(.applicationName)"],
                shortTitle: "Recent Bookmarks",
                systemImageName: "clock"
            )
            AppShortcut(
                intent: ShowFavoritesIntent(),
                phrases: ["Show my favorites in \(.applicationName)"],
                shortTitle: "Favorites",
                systemImageName: "star"
            )
            AppShortcut(
                intent: ShowForgottenIntent(),
                phrases: ["Show forgotten bookmarks in \(.applicationName)"],
                shortTitle: "Forgotten",
                systemImageName: "clock.arrow.circlepath"
            )
            AppShortcut(
                intent: SurpriseMeIntent(),
                phrases: ["Surprise me in \(.applicationName)"],
                shortTitle: "Surprise Me",
                systemImageName: "shuffle"
            )
            AppShortcut(
                intent: OnThisDayIntent(),
                phrases: ["On this day in \(.applicationName)"],
                shortTitle: "On This Day",
                systemImageName: "calendar"
            )
        }
    }
}
