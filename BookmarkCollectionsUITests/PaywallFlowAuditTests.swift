import XCTest
import StoreKitTest

@MainActor
final class PaywallFlowAuditTests: XCTestCase {
    private var application: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        application = XCUIApplication()
        #if os(macOS)
        // AppKit otherwise suppresses the initial window for these value arguments.
        // Foundation still reads the purchase overrides after "--".
        application.launchArguments = ["--", "-ui-testing"]
        #else
        application.launchArguments = ["-ui-testing", "-free-limit", "0"]
        #endif
        // Start locked on both platforms. A Mac that owns Tucked would
        // otherwise read its real shared unlock flag and skip the paywall.
        application.launchArguments += ["-tuckedProUnlocked", "NO"]
        // The cap only applies once the App Store has returned the product.
        // UI tests skip StoreKit, so state that it is on sale.
        application.launchArguments += ["-tuckedForLifeProductAvailable", "YES"]
        application.launchArguments += XCUIApplication.tuckedLaunchDefaults
        application.launch()
    }

    private func launch() -> XCUIApplication {
        #if os(macOS)
        for index in 0..<3 {
            add("Add Link", app: application)
            let field = application.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com")).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.click()
            field.typeText("https://audit.example/capacity-\(index)")
            application.buttons["Save"].click()
            XCTAssertFalse(application.staticTexts["Ten Bookmarks Is Not Enough"].exists)
        }
        #endif
        return application
    }

    /// Opens Settings from the sidebar gear (one back tap from the library on iPhone).
    private func openSettings(app: XCUIApplication) {
        #if os(macOS)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        #else
        app.revealLibrarySidebar()
        #endif
        let gear = app.descendants(matching: .any).matching(identifier: "sidebar.settings").firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5), app.debugDescription)
        gear.clickOrTap()
    }

    private func add(_ title: String, app: XCUIApplication) {
        #if os(macOS)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        if title == "Add Link" {
            app.typeKey("n", modifierFlags: .command)
        } else if title == "New Snippet" {
            app.typeKey("t", modifierFlags: .command)
        } else {
            let menu = app.descendants(matching: .any).matching(identifier: "library.addMenu").firstMatch
            XCTAssertTrue(menu.waitForExistence(timeout: 5), app.debugDescription)
            menu.click()
            app.menuItems[title].click()
        }
        #else
        // A sheet that is still animating closed leaves Add unhittable.
        let addButton = app.buttons["Add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        let hittable = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: addButton)
        wait(for: [hittable], timeout: 5)
        addButton.tap()
        app.buttons[title].tap()
        #endif
    }

    func testNewLinkAtLimitPresentsDismissiblePaywall() {
        let app = launch()
        add("Add Link", app: app)
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.clickOrTap()
        field.typeText("https://audit.example/ui-limit")
        app.buttons["Save"].clickOrTap()
        XCTAssertTrue(app.staticTexts["Ten Bookmarks Is Not Enough"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Restore Purchases"].exists)
        app.buttons["Close"].clickOrTap()
        XCTAssertFalse(app.staticTexts["Ten Bookmarks Is Not Enough"].exists)
    }

    func testNewSnippetAtLimitPresentsPaywall() {
        let app = launch()
        add("New Snippet", app: app)
        let editor = app.textViews["Snippet text"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.clickOrTap()
        editor.typeText("Disposable audit snippet")
        app.buttons["Save"].clickOrTap()
        XCTAssertTrue(app.staticTexts["Ten Bookmarks Is Not Enough"].waitForExistence(timeout: 5))

        // The paywall opens over the editor; closing it gives the draft back.
        app.buttons["Close"].clickOrTap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Disposable audit snippet")
    }

    #if os(iOS)
    func testWidgetRouteIsDiscardedOverDraftAndPaywall() throws {
        let app = launch()
        let route = try XCTUnwrap(URL(string: "com.loweffortapps.tucked://route/v1/addLink"))
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com")).firstMatch
        add("New Snippet", app: app)
        let editor = app.textViews["Snippet text"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap()
        editor.typeText("Keep this draft")
        XCUIDevice.shared.system.open(route)
        XCTAssertEqual(editor.value as? String, "Keep this draft")
        app.buttons["Save"].tap()
        let paywall = app.staticTexts["Ten Bookmarks Is Not Enough"]
        XCTAssertTrue(paywall.waitForExistence(timeout: 5))
        XCUIDevice.shared.system.open(route)
        XCTAssertTrue(paywall.exists)
        app.buttons["Close"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Keep this draft")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 5))
        XCTAssertFalse(field.waitForExistence(timeout: 2))
        XCUIDevice.shared.system.open(route)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
    }
    #endif

    func testSettingsUnlockRowOpensPaywallAndOffersRestoreWhenLocked() {
        let app = launch()
        openSettings(app: app)
        let restore = app.buttons["settings.restorePurchases"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5), app.debugDescription)
        let unlock = app.buttons["settings.unlock"]
        XCTAssertTrue(unlock.exists)
        unlock.clickOrTap()
        XCTAssertTrue(app.staticTexts["Ten Bookmarks Is Not Enough"].waitForExistence(timeout: 5))
    }

    func testExportRemainsAvailableWhenLocked() throws {
        let app = launch()
        openSettings(app: app)
        let export = app.buttons["settings.exportJSON"]
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        export.clickOrTap()
        #if os(macOS)
        let panel = app.descendants(matching: .sheet).matching(identifier: "save-panel").firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(panel.buttons["OKButton"].isEnabled)
        panel.buttons["CancelButton"].click()
        #else
        // The native Files exporter exposes Cancel to XCTest. Its Save button
        // is visible on screen but absent from the accessibility snapshot.
        // Files can also expose a one-point Cancel proxy before the actual button.
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), app.debugDescription)
        let route = try XCTUnwrap(URL(string: "com.loweffortapps.tucked://route/v1/addLink"))
        XCUIDevice.shared.system.open(route)
        XCTAssertTrue(cancel.isHittable)
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        XCTAssertTrue(export.isHittable, app.debugDescription)
        #endif
        XCTAssertFalse(app.staticTexts["Ten Bookmarks Is Not Enough"].exists)
    }
    func testPurchaseClearsRestoreErrorAndUnlocksRunningApp() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.arguments.contains("-storekit-audit"), "Run purchase UI tests with the Tucked Audit scheme.")
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Audit", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: fixture)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        defer { session.clearTransactions() }
        application.terminate()
        // The app consults StoreKit under UI testing only for the local audit.
        application.launchArguments.append("-storekit-audit")
        application.launch()
        let app = launch()
        add("Add Link", app: app)
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.clickOrTap()
        field.typeText("https://audit.example/purchase-flow")
        app.buttons["Save"].clickOrTap()
        XCTAssertTrue(app.staticTexts["Ten Bookmarks Is Not Enough"].waitForExistence(timeout: 5))
        // With the local StoreKit configuration attached, the product loads:
        // the price comes from StoreKit and Unlock is enabled.
        XCTAssertTrue(app.staticTexts["$4.99"].waitForExistence(timeout: 5), app.debugDescription)
        let unlock = app.buttons["Unlock Tucked for Life"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 5))
        XCTAssertTrue(unlock.isEnabled)
        #if os(macOS)
        // The restore button can sit below the paywall scroll view's visible bounds.
        let paywallScroll = app.scrollViews.containing(.button, identifier: "Restore Purchases").firstMatch
        paywallScroll.scroll(byDeltaX: 0, deltaY: -300)
        #else
        for _ in 0..<3 {
            if app.buttons["Restore Purchases"].isHittable { break }
            app.scrollViews.firstMatch.swipeUp()
        }
        #endif
        app.buttons["Restore Purchases"].clickOrTap()
        let restoreError = app.staticTexts["No Tucked for Life purchase was found for this Apple Account."]
        XCTAssertTrue(restoreError.waitForExistence(timeout: 5))
        app.buttons["Unlock Tucked for Life"].clickOrTap()
        XCTAssertTrue(restoreError.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Ten Bookmarks Is Not Enough"].waitForNonExistence(timeout: 5), "A verified purchase must close the paywall instead of offering another unlock.")
        let paywall = XCTAttachment(screenshot: app.screenshot())
        paywall.name = "Library after verified purchase"
        paywall.lifetime = .keepAlways
        add(paywall)
        // The paywall returns to the kept Add Link draft. Close it. (Saving here
        // would still read the "-tuckedProUnlocked NO" launch argument, which
        // shadows the shared unlock flag for this test process.)
        let cancel = app.buttons["Cancel"]
        if cancel.waitForExistence(timeout: 2) {
            cancel.clickOrTap()
            XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        }
        openSettings(app: app)
        let badge = app.descendants(matching: .any).matching(identifier: "settings.proBadge").firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(session.allTransactions().count, 1, "The local StoreKit session must own this transaction.")
        let unlocked = XCTAttachment(screenshot: app.screenshot())
        unlocked.name = "Same-instance unlocked Settings"
        unlocked.lifetime = .keepAlways
        add(unlocked)
    }
}

private extension XCUIElement {
    func clickOrTap() {
        #if os(macOS)
        click()
        #else
        tap()
        #endif
    }
}
