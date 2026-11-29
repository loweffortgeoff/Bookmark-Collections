import AppIntents

/// Tucked's 8 default Siri and Spotlight phrases (product spec §4). Phrase
/// text is frozen once shipped.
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
