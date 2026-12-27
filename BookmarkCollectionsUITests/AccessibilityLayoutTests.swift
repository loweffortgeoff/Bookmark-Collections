import XCTest

#if os(iOS)
@MainActor
final class AccessibilityLayoutTests: XCTestCase {
    func testQuickFiltersPreserveSearchAndClearEmptyResults() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone)
        let app = XCUIApplication.tucked()
        app.launch()
        let images = app.buttons["filter.library.images"]
        XCTAssertTrue(images.waitForExistence(timeout: 5))
        images.tap()
        XCTAssertTrue(images.isSelected)
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("Seeded Active")
        let clear = app.buttons["Clear Filter"]
        XCTAssertTrue(clear.waitForExistence(timeout: 4))
        clear.tap()
        XCTAssertTrue(app.buttons["bookmark.seeded-active"].waitForExistence(timeout: 4))
        XCTAssertEqual(search.value as? String, "Seeded Active")
        XCTAssertTrue(app.buttons["filter.library.allItems"].isSelected)
        app.buttons["filter.library.favorites"].tap()
        XCTAssertTrue(app.buttons["bookmark.seeded-active"].exists)
        XCTAssertFalse(app.buttons["bookmark.22222222-2222-2222-2222-222222222222"].exists)
    }

    func testLargestTextUsesReadableCardsAndReachableSnippetControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let card = app.buttons["bookmark.22222222-2222-2222-2222-222222222222"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        // A regular-width split view reserves part of the window for the sidebar.
        let sidebar = app.navigationBars["Bookmarks"]
        let sidebarWidth = sidebar.exists ? sidebar.frame.intersection(app.frame).width : 0
        XCTAssertGreaterThan(card.frame.width, (app.frame.width - sidebarWidth) * 0.8, app.debugDescription)
        let grid = XCTAttachment(screenshot: app.screenshot())
        grid.name = "Largest text populated grid"
        grid.lifetime = .keepAlways
        add(grid)
        card.tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Cancel"].isHittable)
        XCTAssertTrue(app.buttons["Save"].isHittable)
        let editor = XCTAttachment(screenshot: app.screenshot())
        editor.name = "Largest text snippet editor"
        editor.lifetime = .keepAlways
        add(editor)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        let cardFrame = card.frame
        app.buttons["selection.toggle"].tap()
        let delete = app.buttons["selection.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(card.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(card.frame.maxX, app.frame.maxX)
        XCTAssertEqual(card.frame.width, cardFrame.width, accuracy: 1)
        card.tap()
        XCTAssertTrue(delete.isHittable)
        let selection = XCTAttachment(screenshot: app.screenshot())
        selection.name = "Largest text selection controls"
        selection.lifetime = .keepAlways
        add(selection)
    }

    func testWidgetSearchAcceptsTypingAtLargestTextSize() throws {
        let app = XCUIApplication.tucked(["-ui-testing", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        app.launch()
        let snippet = app.buttons["bookmark.22222222-2222-2222-2222-222222222222"]
        XCTAssertTrue(snippet.waitForExistence(timeout: 5))
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: "com.loweffortapps.tucked://route/v1/search")))
        let search = app.searchFields.firstMatch
        guard search.waitForExistence(timeout: 5) else { return XCTFail(app.debugDescription) }
        // No tap to focus. Typing must immediately filter the library.
        search.typeText("Seeded Active")
        XCTAssertTrue(snippet.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["bookmark.seeded-active"].waitForExistence(timeout: 5))
    }

    func testLargestTextDarkLinkEditorAndSettingsRemainReachable() {
        // iOS ignores an -AppleInterfaceStyle launch argument. Set the
        // simulator's appearance, and restore it for the next test.
        let device = XCUIDevice.shared
        let originalAppearance = device.appearance
        device.appearance = .dark
        addTeardownBlock { @MainActor in device.appearance = originalAppearance }
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let search = app.searchFields.firstMatch
        if !search.exists {
            // The iPad toolbar can collapse search to a button.
            let button = app.buttons["Search"]
            XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
            button.tap()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5), app.debugDescription)
        search.tap()
        // Submit so the keyboard closes; at this size the context menu's
        // lower items otherwise sit under it.
        search.typeText("Seeded Active\n")
        let card = app.buttons["bookmark.seeded-active"]
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        card.press(forDuration: 1)
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Cancel"].isHittable)
        XCTAssertTrue(app.buttons["Save"].isHittable)
        let editor = XCTAttachment(screenshot: app.screenshot())
        editor.name = "Largest text dark link editor"
        editor.lifetime = .keepAlways
        add(editor)
        app.buttons["Cancel"].tap()
        // Relaunch the disposable library, then open Settings from the
        // sidebar gear (one back tap from All Items on iPhone).
        app.terminate()
        app.launch()
        app.revealLibrarySidebar()
        let gear = app.buttons["sidebar.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(gear.isHittable)
        let sidebar = XCTAttachment(screenshot: app.screenshot())
        sidebar.name = "Largest text dark sidebar Settings gear"
        sidebar.lifetime = .keepAlways
        add(sidebar)
        gear.tap()
        XCTAssertTrue(app.buttons["settings.importLinks"].waitForExistence(timeout: 3))
        let settings = XCTAttachment(screenshot: app.screenshot())
        settings.name = "Largest text dark Settings"
        settings.lifetime = .keepAlways
        add(settings)
        XCTAssertTrue(app.buttons["Done"].isHittable)
        app.buttons["Done"].tap()
    }

}
#endif
