import XCTest

@MainActor
final class BookmarkCollectionsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication.tucked()
        app.launch()
    }

    func testPrimaryLibraryDestinationsAreReachable() {
        showSidebarIfNeeded()
        XCTAssertTrue(destinationElement("destination.allItems").waitForExistence(timeout: 5))

        activate(destinationElement("destination.favorites"))
        XCTAssertTrue(identified("library.favorites").waitForExistence(timeout: 2))

        showSidebarIfNeeded()
        activate(destinationElement("destination.forgotten"))
        XCTAssertTrue(identified("library.forgotten").waitForExistence(timeout: 2))

        showSidebarIfNeeded()
        activate(destinationElement("destination.collections"))
        XCTAssertTrue(
            identified("library.collection").waitForExistence(timeout: 2)
                || app.navigationBars["Reading"].exists
        )

        showSidebarIfNeeded()
        activate(destinationElement("destination.recentlyDeleted"))
        XCTAssertTrue(identified("library.recentlyDeleted").waitForExistence(timeout: 2))
    }

    func testAddLinkShowsAlreadyTuckedNoticeAndViewsExistingItem() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        XCTAssertTrue(identified("bookmark.seeded-active").waitForExistence(timeout: 5))

        #if os(macOS)
        app.typeKey("n", modifierFlags: .command)
        #else
        app.buttons["Add"].tap()
        app.buttons["Add Link"].tap()
        #endif
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "https://example.com")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("https://example.com/seeded-active")

        #if os(iOS)
        // The Label's symbol can inherit the same identifier as the notice.
        let notice = app.staticTexts["addBookmark.existingMatchNotice"].firstMatch
        #else
        let notice = identified("addBookmark.existingMatchNotice")
        #endif
        XCTAssertTrue(notice.waitForExistence(timeout: 5), app.debugDescription)
        // macOS exposes static text as the value; iOS as the label.
        let noticeText = notice.label + " " + ((notice.value as? String) ?? "")
        XCTAssertTrue(noticeText.contains("Already tucked"), noticeText)
        XCTAssertTrue(noticeText.contains("Reading"), noticeText)

        let view = identified("addBookmark.viewExisting")
        XCTAssertTrue(view.exists)
        activate(view)

        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(identified("bookmark.seeded-active").waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Already tucked View focuses the existing card"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testSeededCardOpensEditorFromContextMenu() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        let card = identified("bookmark.seeded-active")
        XCTAssertTrue(card.waitForExistence(timeout: 5))

        activateContextMenu(on: card)
        activate(contextMenuItem("Edit"))

        XCTAssertTrue(identified("bookmarkEditor").waitForExistence(timeout: 2))
        let editorScreenshot = XCTAttachment(screenshot: app.screenshot())
        editorScreenshot.name = "Seeded Card Editor Opened"
        editorScreenshot.lifetime = .keepAlways
        add(editorScreenshot)
    }

    func testDirectInfoShowsSnippetAndImageActions() {
        let snippet = identified("info.open.22222222-2222-2222-2222-222222222222")
        XCTAssertTrue(snippet.waitForExistence(timeout: 5))
        XCTAssertEqual(snippet.label, "Get Info for Seeded Snippet")
        activateInfo(snippet)
        let copy = app.buttons["Copy Text"]
        XCTAssertTrue(copy.waitForExistence(timeout: 3))
        activate(copy)
        XCTAssertTrue(app.buttons["Copied"].waitForExistence(timeout: 2))
        activate(app.buttons["Done"])

        switchViewMode(to: "List")
        let image = identified("info.open.11111111-1111-1111-1111-111111111111")
        XCTAssertTrue(image.waitForExistence(timeout: 3))
        activateInfo(image)
        let view = app.buttons["View Image"]
        XCTAssertTrue(view.waitForExistence(timeout: 3))
        activate(view)
        XCTAssertTrue(identified("imageViewer").waitForExistence(timeout: 3))
        let close = app.buttons["imageViewer.done"]
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        activate(close)
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))
        activate(app.buttons["Done"])
        XCTAssertTrue(identified("bookmarkRow.seeded-active").waitForExistence(timeout: 3))
    }

    func testInfoSheetMovesCollectionViaChipsAndTogglesFavoriteStar() {
        let card = identified("bookmark.seeded-active")
        XCTAssertTrue(card.waitForExistence(timeout: 5))

        activateContextMenu(on: card)
        activate(contextMenuItem("Get Info"))
        XCTAssertTrue(identified("bookmarkInfo").waitForExistence(timeout: 3))

        #if os(iOS)
        for title in ["Open Link", "Copy URL"] {
            let action = app.buttons[title]
            XCTAssertGreaterThan(action.frame.width, action.frame.height, title)
        }
        #endif
        let infoScreenshot = XCTAttachment(screenshot: app.screenshot())
        infoScreenshot.name = "Seeded Card Info Opened"
        infoScreenshot.lifetime = .keepAlways
        add(infoScreenshot)

        // Star starts On for Seeded Active.
        let star = identified("info.favoriteButton")
        XCTAssertTrue(star.waitForExistence(timeout: 3))
        XCTAssertEqual(star.label, "Favorite")
        XCTAssertEqual(star.value as? String, "On")

        // Toggle star Off.
        activate(star)
        XCTAssertEqual(star.value as? String, "Off")

        // Move item out of Reading via None chip.
        let noneChip = identified("info.collectionChip.none")
        XCTAssertTrue(noneChip.waitForExistence(timeout: 3))
        activate(noneChip)

        // Close Info and confirm card reflects updated organization and Favorite state.
        activate(app.buttons["Done"])
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        let updatedValue = card.value as? String ?? ""
        XCTAssertFalse(updatedValue.contains("Favorite"), updatedValue)
        XCTAssertFalse(updatedValue.contains("Reading"), updatedValue)

        // Reopen Info, move back to Reading via chip, and star back On.
        activateContextMenu(on: card)
        activate(contextMenuItem("Get Info"))
        XCTAssertTrue(identified("bookmarkInfo").waitForExistence(timeout: 3))

        let readingChip = app.buttons["Reading"]
        XCTAssertTrue(readingChip.waitForExistence(timeout: 3))
        activate(readingChip)

        let starAgain = identified("info.favoriteButton")
        XCTAssertTrue(starAgain.waitForExistence(timeout: 3))
        activate(starAgain)
        XCTAssertEqual(starAgain.value as? String, "On")

        activate(app.buttons["Done"])
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        let restoredValue = card.value as? String ?? ""
        XCTAssertTrue(restoredValue.contains("Favorite"), restoredValue)
        XCTAssertTrue(restoredValue.contains("Reading"), restoredValue)
    }

    func testCollectionEditorCreatesEditsAndClearsIcon() {
        showSidebarIfNeeded()
        let readingRow = destinationElement("destination.collections")
        XCTAssertTrue(readingRow.waitForExistence(timeout: 5))

        // Edit existing collection from sidebar context menu.
        activateContextMenu(on: readingRow)
        activate(contextMenuItem("Edit"))
        XCTAssertTrue(identified("collectionEditor").waitForExistence(timeout: 3))

        // Pick a custom symbol (book) from Suggested.
        let bookSymbol = identified("collectionEditor.symbol.book")
        XCTAssertTrue(bookSymbol.waitForExistence(timeout: 3))
        activate(bookSymbol)

        // Use Default button should now appear.
        let clearButton = identified("collectionEditor.clearIcon")
        XCTAssertTrue(clearButton.waitForExistence(timeout: 3))

        // Save with custom icon.
        activate(identified("collectionEditor.save"))
        XCTAssertTrue(identified("collectionEditor").waitForNonExistence(timeout: 3))

        // Reopen Edit and clear icon back to default folder.
        activateContextMenu(on: readingRow)
        activate(contextMenuItem("Edit"))
        XCTAssertTrue(identified("collectionEditor").waitForExistence(timeout: 3))
        XCTAssertTrue(identified("collectionEditor.clearIcon").waitForExistence(timeout: 3))
        activate(identified("collectionEditor.clearIcon"))
        XCTAssertTrue(identified("collectionEditor.clearIcon").waitForNonExistence(timeout: 2))
        activate(identified("collectionEditor.save"))
        XCTAssertTrue(identified("collectionEditor").waitForNonExistence(timeout: 3))
    }

    #if os(iOS)
    func testStaleWidgetLinkShowsUnavailableAndCanBeRestored() throws {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        let card = identified("bookmark.seeded-active")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        activateContextMenu(on: card)
        activate(contextMenuItem("Delete"))
        XCTAssertTrue(card.waitForNonExistence(timeout: 5))

        // Deliver the URL an old timeline still holds, without racing WidgetKit.
        let route = try XCTUnwrap(URL(string: "com.loweffortapps.tucked://route/v1/bookmark/44444444-4444-4444-4444-444444444444"))
        XCUIDevice.shared.system.open(route)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.staticTexts["This item is no longer available in Tucked."].waitForExistence(timeout: 5))
        alert.buttons["OK"].tap()
        showSidebarIfNeeded()
        activate(destinationElement("destination.recentlyDeleted"))
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        activateContextMenu(on: card)
        activate(contextMenuItem("Restore"))
        XCTAssertTrue(card.waitForNonExistence(timeout: 5))
        showSidebarIfNeeded()
        activate(destinationElement("destination.favorites"))
        XCTAssertTrue(card.waitForExistence(timeout: 5))
    }
    #endif

    func testPermanentDeletionRequiresConfirmation() {
        showSidebarIfNeeded()
        let recentlyDeleted = destinationElement("destination.recentlyDeleted")
        XCTAssertTrue(recentlyDeleted.waitForExistence(timeout: 5))
        activate(recentlyDeleted)
        let card = identified("bookmark.seeded-deleted")
        XCTAssertTrue(card.waitForExistence(timeout: 2))

        activateContextMenu(on: card)
        activate(contextMenuItem("Delete Permanently"))

        XCTAssertTrue(
            identified("Delete Permanently?").waitForExistence(timeout: 2)
        )
    }

    func testEmptyRecentlyDeletedRequiresConfirmation() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.recentlyDeleted"))
        let emptyButton = identified("recentlyDeleted.empty")
        XCTAssertTrue(emptyButton.waitForExistence(timeout: 2))

        activate(emptyButton)

        XCTAssertTrue(
            identified("Empty Recently Deleted?").waitForExistence(timeout: 2)
        )
    }

    func testSelectionModeEndsWhenDestinationChanges() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        let selectButton = identified("selection.toggle")
        XCTAssertTrue(selectButton.waitForExistence(timeout: 5))
        activate(selectButton)
        activate(identified("bookmark.seeded-active"))
        XCTAssertTrue(identified("selection.delete").waitForExistence(timeout: 2))

        showSidebarIfNeeded()
        activate(destinationElement("destination.recentlyDeleted"))
        XCTAssertTrue(identified("library.recentlyDeleted").waitForExistence(timeout: 5))
        XCTAssertFalse(identified("selection.delete").exists)
    }

    func testBookmarkCardExposesOrganizationAndFavoriteState() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        let card = identified("bookmark.seeded-active")
        XCTAssertTrue(card.waitForExistence(timeout: 5))

        XCTAssertEqual(card.label, "Seeded Active")
        let value = card.value as? String ?? ""
        XCTAssertTrue(value.contains("example.com"))
        XCTAssertTrue(value.contains("Reading"))
        XCTAssertTrue(value.contains("Favorite"))
    }

    func testListModeShowsRowsAndKeepsContextMenu() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        XCTAssertTrue(identified("bookmark.seeded-active").waitForExistence(timeout: 5))

        switchViewMode(to: "List")

        let row = identified("bookmarkRow.seeded-active")
        XCTAssertTrue(row.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(identified("bookmark.seeded-active").exists)

        #if os(macOS)
        let listScreenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        #else
        let listScreenshot = XCTAttachment(screenshot: app.screenshot())
        #endif
        listScreenshot.name = "Library List Mode"
        listScreenshot.lifetime = .keepAlways
        add(listScreenshot)

        activateContextMenu(on: row)
        let getInfo = contextMenuItem("Get Info")
        XCTAssertTrue(getInfo.waitForExistence(timeout: 2), app.debugDescription)
        activate(getInfo)
        XCTAssertTrue(identified("bookmarkInfo").waitForExistence(timeout: 3))
        activate(app.buttons["Done"])
        XCTAssertTrue(identified("bookmarkInfo").waitForNonExistence(timeout: 3))

        switchViewMode(to: "Grid")
        XCTAssertTrue(identified("bookmark.seeded-active").waitForExistence(timeout: 5))
        XCTAssertFalse(identified("bookmarkRow.seeded-active").exists)
    }

    func testListModeSelectionBarWorks() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.allItems"))
        XCTAssertTrue(identified("bookmark.seeded-active").waitForExistence(timeout: 5))

        switchViewMode(to: "List")

        let firstRow = identified("bookmarkRow.seeded-portrait")
        let secondRow = identified("bookmarkRow.seeded-wide")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(secondRow.waitForExistence(timeout: 5), app.debugDescription)

        let selectButton = identified("selection.toggle")
        XCTAssertTrue(selectButton.waitForExistence(timeout: 5))
        activate(selectButton)
        activate(firstRow)
        activate(secondRow)

        let favoriteButton = identified("selection.favorite")
        XCTAssertTrue(favoriteButton.waitForExistence(timeout: 2))
        activate(favoriteButton)

        XCTAssertTrue(identified("selection.delete").waitForNonExistence(timeout: 3))
        XCTAssertTrue(((firstRow.value as? String) ?? "").contains("Favorite"))
        XCTAssertTrue(((secondRow.value as? String) ?? "").contains("Favorite"))

        switchViewMode(to: "Grid")
    }

    private func switchViewMode(to mode: String) {
        #if os(macOS)
        app.typeKey(mode == "List" ? "2" : "1", modifierFlags: .command)
        #else
        let sortMenu = identified("library.sortMenu")
        let trigger = sortMenu.exists ? sortMenu : app.buttons["Sort"]
        XCTAssertTrue(trigger.waitForExistence(timeout: 5), app.debugDescription)
        activate(trigger)
        let option = app.buttons[mode]
        if !option.waitForExistence(timeout: 1) {
            let viewSubmenu = app.buttons["View"]
            if viewSubmenu.exists {
                activate(viewSubmenu)
            }
        }
        XCTAssertTrue(option.waitForExistence(timeout: 2), app.debugDescription)
        activate(option)
        #endif
    }

    func testAddMenuOffersPhotosFilesAndClipboard() {
        let menu = identified("library.addMenu")
        XCTAssertTrue(menu.waitForExistence(timeout: 5), app.debugDescription)
        activate(menu)

        #if os(macOS)
        // Scope to the open pop-up: the File menu carries the same titles.
        let items = menu.descendants(matching: .menuItem)
        XCTAssertTrue(items["Add Photos…"].waitForExistence(timeout: 2), app.debugDescription)
        XCTAssertTrue(items["Add Screenshots…"].exists)
        XCTAssertTrue(items["Add Image Files…"].exists)
        XCTAssertTrue(items["Add from Clipboard"].exists)
        XCTAssertFalse(items["Settings"].exists, "The Mac reaches Settings from the sidebar and ⌘, (spec §4.1).")
        app.typeKey(.escape, modifierFlags: [])

        app.menuBars.menuBarItems["File"].click()
        XCTAssertTrue(app.menuItems["Add Photos…"].waitForExistence(timeout: 2), app.debugDescription)
        XCTAssertTrue(app.menuItems["Add Screenshots…"].exists)
        XCTAssertTrue(app.menuItems["Add Image Files…"].exists)
        app.typeKey(.escape, modifierFlags: [])
        #else
        XCTAssertTrue(app.buttons["Add Photos…"].waitForExistence(timeout: 2), app.debugDescription)
        XCTAssertTrue(app.buttons["Add Screenshots…"].exists)
        XCTAssertTrue(app.buttons["Add Image Files…"].exists)
        XCTAssertTrue(app.buttons["Add from Clipboard"].exists)
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertTrue(app.buttons["Settings"].exists, "Compact keeps Settings in the + menu (spec §4.1).")
        }
        #endif
    }

    func testSettingsExposesImportExportAndICloudStatus() {
        showSidebarIfNeeded()
        let gear = identified("sidebar.settings")
        XCTAssertTrue(gear.waitForExistence(timeout: 5), app.debugDescription)
        activate(gear)

        XCTAssertTrue(identified("settings.importLinks").waitForExistence(timeout: 2))
        XCTAssertTrue(identified("settings.exportHTML").exists)
        XCTAssertTrue(identified("settings.exportJSON").exists)
        XCTAssertTrue(identified("settings.checkBrokenLinks").exists)
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.syncStatus")))
        // On iPad the form sheet is short, so these rows can sit below the fold.
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.syncLastPush")))
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.syncLastPull")))
        // The list creates rows lazily; We Also Make and About sit below the fold.
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.otherApp.6806063498")))
        XCTAssertFalse(identified("settings.otherApp.6792490401").exists, "Tucked must not list itself.")
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.version")))
        XCTAssertTrue(identified("settings.rateReview").exists)
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.privacyPolicy")))
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.support")))
        XCTAssertTrue(scrollSettingsUntilExists(identified("settings.website")))
        XCTAssertFalse(identified("settings.accentColor").exists)
    }

    /// Scrolls the Settings form at most four times until `element` exists.
    private func scrollSettingsUntilExists(_ element: XCUIElement) -> Bool {
        for _ in 0..<4 {
            if element.waitForExistence(timeout: 1) { return true }
            #if os(iOS)
            app.swipeUp()
            #else
            app.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: -400)
            #endif
        }
        return element.waitForExistence(timeout: 1)
    }

    func testImagesDestinationShowsOnlyImageItems() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.images"))

        let imageCard = identified("bookmark.11111111-1111-1111-1111-111111111111")
        XCTAssertTrue(imageCard.waitForExistence(timeout: 5))
        XCTAssertFalse(identified("bookmark.seeded-active").exists)
    }

    func testSnippetsDestinationShowsOnlyTextItems() {
        showSidebarIfNeeded()
        activate(destinationElement("destination.snippets"))

        let snippetCard = identified("bookmark.22222222-2222-2222-2222-222222222222")
        XCTAssertTrue(snippetCard.waitForExistence(timeout: 5))
        XCTAssertFalse(identified("bookmark.seeded-active").exists)
        XCTAssertFalse(identified("bookmark.11111111-1111-1111-1111-111111111111").exists)
    }

    func testAppLaunches() {
        let app = XCUIApplication.tucked()
        app.launch()

        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(identifier: "library.allItems")
                .firstMatch
                .waitForExistence(timeout: 5)
        )
    }

    private func activateContextMenu(on element: XCUIElement) {
        #if os(macOS)
        element.rightClick()
        #else
        // The first scroll view may be the horizontal quick filters.
        let library = app.scrollViews.containing(.any, identifier: element.identifier).firstMatch
        // Partially visible cards can report hittable with their center offscreen.
        for _ in 0..<5 {
            if app.frame.contains(element.frame) { break }
            library.swipeUp()
        }
        XCTAssertTrue(app.frame.contains(element.frame))
        XCTAssertTrue(element.isHittable)

        let targetScreenshot = XCTAttachment(screenshot: app.screenshot())
        targetScreenshot.name = "Context Menu Target Fully Visible"
        targetScreenshot.lifetime = .keepAlways
        add(targetScreenshot)
        element.press(forDuration: 1)
        #endif
    }

    private func identified(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func destinationElement(_ identifier: String) -> XCUIElement {
        // Sidebar rows are tappable cells whose labels (the row's sub-elements)
        // receive tap focus, not the row element itself. In a UI-testing
        // process, VoiceOver is disabled, so the identifier can land on the
        // label while only the parent cell is hittable. Prefer the hittable
        // ancestor cell; fall back to any identifier match.
        let byIdentifier = app.descendants(matching: .any).matching(identifier: identifier)
        let cell = byIdentifier.cells.firstMatch
        if cell.exists { return cell }
        let element = byIdentifier.firstMatch
        _ = element.waitForExistence(timeout: 5)
        #if os(macOS)
        scrollSidebarIfClipped(element)
        #endif
        return element
    }

    #if os(macOS)
    /// At the default 900 x 450 window the sidebar overflows. Its last row
    /// (Recently Deleted) ends below the sidebar's bottom edge, and a click at
    /// the row's center can miss. Scroll the sidebar to the end first.
    private func scrollSidebarIfClipped(_ element: XCUIElement) {
        let sidebar = app.outlines.firstMatch
        guard element.exists, sidebar.exists,
              element.frame.maxY > app.windows.firstMatch.frame.maxY - 16
        else { return }
        sidebar.scroll(byDeltaX: 0, deltaY: -200)
    }
    #endif

    private func contextMenuItem(_ title: String) -> XCUIElement {
        #if os(macOS)
        app.menuItems[title]
        #else
        app.buttons[title]
        #endif
    }

    private func activateInfo(_ button: XCUIElement) {
        #if os(macOS)
        // The underlying card also covers this point in the accessibility tree.
        button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        #else
        button.tap()
        #endif
    }

    private func activate(_ element: XCUIElement) {
        #if os(macOS)
        element.click()
        #else
        if element.isHittable {
            element.tap()
        } else {
            // Sidebar rows under the native (untinted) selection can report
            // hittable=false in the testing process even when visible; a
            // coordinate tap goes through hit-testing at the frame center.
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        #endif
    }

    private func showSidebarIfNeeded() {
        #if !os(macOS)
        app.revealLibrarySidebar()
        #endif
    }
}
