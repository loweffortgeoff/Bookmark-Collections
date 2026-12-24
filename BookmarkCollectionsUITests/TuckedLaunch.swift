import XCTest

extension XCUIApplication {
    /// Arguments every UI test launch adds after its own.
    ///
    /// Debug builds share restoration state with the installed Tucked Testing
    /// copy. Ignore its saved windows so a menu-bar-only session cannot hide
    /// the library during a test or inherit the test window afterwards.
    static var tuckedLaunchDefaults: [String] {
        #if os(macOS)
        [
            "-ApplePersistenceIgnoreState", "YES",
            "-NSWindow Frame library", "160 180 1100 780 0 0 1920 1049"
        ]
        #else
        []
        #endif
    }

    /// A Tucked app set up for UI tests with `arguments` plus the shared defaults.
    static func tucked(_ arguments: [String] = ["-ui-testing"]) -> XCUIApplication {
        let app = XCUIApplication()
        #if os(macOS)
        // Under XCTest a bare value such as "YES" in the arguments stops the
        // initial window from opening (seen 2026-11-04; the AppKit mechanism
        // is not confirmed). After "--" it does not, and Foundation still
        // reads the arguments as defaults.
        app.launchArguments = ["--"] + arguments + tuckedLaunchDefaults
        #else
        app.launchArguments = arguments + tuckedLaunchDefaults
        #endif
        return app
    }
}

#if os(iOS)
extension XCUIApplication {
    /// Compact navigation uses a native Back button. A split view may already show the sidebar.
    func revealLibrarySidebar() {
        let back = navigationBars.buttons.matching(
            NSPredicate(format: "identifier == %@ OR label == %@", "BackButton", "Bookmarks")
        ).firstMatch
        if back.exists { back.tap() }
    }
}
#endif
