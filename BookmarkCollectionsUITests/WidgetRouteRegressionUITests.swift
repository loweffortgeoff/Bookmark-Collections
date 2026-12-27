import XCTest
#if os(macOS)
import AppKit
#endif

/// Widget and control taps arrive as route URLs. Opening the URL here stands in
/// for the tap, so these checks run without a person at the device.
@MainActor
final class WidgetRouteRegressionUITests: XCTestCase {
    #if os(macOS) && DEBUG
    private let addLinkRoute = URL(string: "com.loweffortapps.tucked.testing://route/v1/addLink")!
    #else
    private let addLinkRoute = URL(string: "com.loweffortapps.tucked://route/v1/addLink")!
    #endif

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// A route while an import summary is open is dropped, not queued.
    /// Pass: no Add Link sheet after the summary closes, then one on a fresh tap.
    func testImportSummaryDropsWidgetRouteUntilFreshTap() {
        // Keep a value after the flag. On Mac a bare flag would take the next
        // default's key as its value and break the window-restoration defaults.
        let app = XCUIApplication.tucked(["-ui-testing", "-ui-test-import-summary", "YES"])
        app.launch()
        openSettings(app)
        let summaryDone = app.buttons["importSummary.done"]
        XCTAssertTrue(summaryDone.waitForExistence(timeout: 5), app.debugDescription)

        open(addLinkRoute, in: app)
        XCTAssertTrue(summaryDone.exists, "The route must not replace the summary")
        XCTAssertFalse(addLinkField(app).waitForExistence(timeout: 2))

        press(summaryDone)
        XCTAssertTrue(summaryDone.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings.importLinks"].waitForExistence(timeout: 5), "Settings stays open")
        XCTAssertFalse(addLinkField(app).waitForExistence(timeout: 2), "The dropped route must not replay")

        open(addLinkRoute, in: app)
        XCTAssertTrue(addLinkField(app).waitForExistence(timeout: 5), app.debugDescription)
    }

    #if os(macOS)
    func testQuickTuckSearchAcceptsTypingAndBackgroundPreservesResults() {
        let app = XCUIApplication.tucked()
        app.launch()
        let snippet = app.buttons["bookmark.22222222-2222-2222-2222-222222222222"]
        XCTAssertTrue(snippet.waitForExistence(timeout: 5))
        let base = addLinkRoute.deletingLastPathComponent()
        open(base.appendingPathComponent("search"), in: app)
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        // No click or keyboard shortcut before typing.
        search.typeText("Seeded Active")
        XCTAssertTrue(snippet.waitForNonExistence(timeout: 5))
        let match = app.buttons["bookmark.seeded-active"]
        XCTAssertTrue(match.waitForExistence(timeout: 5))
        open(base.appendingPathComponent("open"), in: app)
        XCTAssertEqual(search.value as? String, "Seeded Active")
        XCTAssertTrue(match.isHittable)
        XCTAssertFalse(app.sheets.firstMatch.exists)
    }

    /// Close the library with Cmd-W, then trigger one control action.
    /// Pass: one library window comes back with one Add Link sheet.
    func testControlRouteReopensClosedWindowOnce() {
        let app = XCUIApplication.tucked()
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows.firstMatch.waitForNonExistence(timeout: 5))
        let before = runningTuckedPIDs()
        XCTAssertEqual(before.count, 1)

        open(addLinkRoute, in: app)
        XCTAssertTrue(addLinkField(app).waitForExistence(timeout: 5), app.debugDescription)
        // Let a duplicate delivery or a second window show up if there is one.
        sleep(2)
        XCTAssertEqual(app.windows.count, 1, app.debugDescription)
        XCTAssertEqual(addLinkFields(app).count, 1)
        XCTAssertEqual(runningTuckedPIDs(), before, "The route must reach the running app, not a relaunch")
    }

    private func runningTuckedPIDs() -> [pid_t] {
        // Only this build. A previous test's instance may still be exiting.
        guard let id = Bundle(url: builtTucked)?.bundleIdentifier else { return [] }
        return NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .filter { !$0.isTerminated && $0.bundleURL?.standardizedFileURL == builtTucked.standardizedFileURL }
            .map(\.processIdentifier)
    }

    /// The app built next to the UI test runner.
    private var builtTucked: URL {
        #if DEBUG
        let product = "Tucked Testing.app"
        #else
        let product = "Tucked.app"
        #endif
        return Bundle(for: Self.self).bundleURL
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(product)
    }
    #endif

    // MARK: - Helpers

    private func open(_ url: URL, in app: XCUIApplication) {
        #if os(macOS)
        // XCUIApplication.open(_:) relaunches the app, which would hide the bug.
        // Send the URL to the running build next to the test runner instead,
        // not to another installed Tucked copy.
        let tucked = builtTucked
        let delivered = expectation(description: "URL delivered")
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([url], withApplicationAt: tucked, configuration: configuration) { _, error in
            XCTAssertNil(error)
            delivered.fulfill()
        }
        wait(for: [delivered], timeout: 10)
        #else
        XCUIDevice.shared.system.open(url)
        #endif
    }

    private func addLinkFields(_ app: XCUIApplication) -> XCUIElementQuery {
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com"))
    }

    private func addLinkField(_ app: XCUIApplication) -> XCUIElement {
        addLinkFields(app).firstMatch
    }

    private func openSettings(_ app: XCUIApplication) {
        #if os(macOS)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        #else
        app.revealLibrarySidebar()
        #endif
        let gear = app.descendants(matching: .any).matching(identifier: "sidebar.settings").firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5), app.debugDescription)
        press(gear)
    }

    private func press(_ element: XCUIElement) {
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }
}
