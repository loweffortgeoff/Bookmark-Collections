import XCTest

#if os(macOS)
@MainActor
final class MacCommandSharingUITests: XCTestCase {
    func testImageAndSnippetOpenAndShareThroughNativeMenu() {
        let app = XCUIApplication.tucked()
        app.launch()
        let image = app.buttons["bookmark.11111111-1111-1111-1111-111111111111"]
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        image.click()
        XCTAssertTrue(app.descendants(matching: .any)["imageViewer"].waitForExistence(timeout: 3))
        app.buttons["Done"].click()
        shareFromMenu(app)
        XCTAssertTrue(app.buttons["Share Image"].waitForExistence(timeout: 3))
        capture(app, "Mac image Share")
        app.buttons["Cancel"].click()

        let snippet = app.buttons["bookmark.22222222-2222-2222-2222-222222222222"]
        snippet.click()
        // The Mac sheet does not expose the editor's root identifier.
        XCTAssertTrue(app.textViews["Snippet text"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].click()
        shareFromMenu(app)
        XCTAssertTrue(app.buttons["Share Snippet"].waitForExistence(timeout: 3))
        capture(app, "Mac snippet Share")
        app.buttons["Cancel"].click()

        let link = app.buttons["bookmark.seeded-active"]
        link.rightClick()
        app.menuItems["Get Info"].click()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 3))
        app.buttons["Done"].click()
        shareFromMenu(app)
        XCTAssertTrue(app.buttons["Share Bookmark"].waitForExistence(timeout: 3))
        capture(app, "Mac link Share")
        app.buttons["Cancel"].click()

        let search = app.searchFields.firstMatch
        search.click()
        search.typeText("no item can match this filter")
        app.menuBars.menuBarItems["Bookmark"].click()
        XCTAssertFalse(app.menuItems["Share"].isEnabled)
        XCTAssertFalse(app.menuItems["Open"].isEnabled)
        XCTAssertFalse(app.menuItems["Move to Recently Deleted"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
    }

    /// Settings… ⌘, routes through the menu bar router, so it reopens a
    /// closed library window with Settings showing (spec §4.1).
    func testSettingsCommandReopensClosedWindow() {
        let app = XCUIApplication.tucked()
        app.launch()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sidebar.settings"].exists)
        captureWindow(window, "Mac sidebar footer Settings gear")
        #if DEBUG
        app.menuBars.menuBarItems["Tucked Testing"].click()
        #else
        app.menuBars.menuBarItems["Tucked"].click()
        #endif
        XCTAssertTrue(app.menuItems["Settings…"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows.firstMatch.waitForNonExistence(timeout: 5))
        app.typeKey(",", modifierFlags: .command)

        XCTAssertTrue(app.buttons["settings.importLinks"].waitForExistence(timeout: 5), app.debugDescription)
        captureWindow(app.windows.firstMatch, "Mac Settings after Cmd-W then Cmd-comma")
    }

    /// The window only, so other apps on screen stay out of the attachment.
    private func captureWindow(_ window: XCUIElement, _ name: String) {
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Cmd+Delete in a text field is "delete to line start". With a sheet
    /// open it must not reach the Bookmark menu's "Move to Recently Deleted".
    func testCommandDeleteInSnippetEditorDoesNotDeleteTheSnippet() {
        let app = XCUIApplication.tucked()
        app.launch()
        let snippet = app.buttons["bookmark.22222222-2222-2222-2222-222222222222"]
        XCTAssertTrue(snippet.waitForExistence(timeout: 5))
        snippet.click()
        let editor = app.textViews["Snippet text"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        app.typeKey(.delete, modifierFlags: .command)
        app.buttons["Cancel"].click()

        XCTAssertTrue(snippet.waitForExistence(timeout: 3))
        app.menuBars.menuBarItems["Bookmark"].click()
        XCTAssertTrue(app.menuItems["Move to Recently Deleted"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
    }

    private func shareFromMenu(_ app: XCUIApplication) {
        app.menuBars.menuBarItems["Bookmark"].click()
        app.menuItems["Share"].click()
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
