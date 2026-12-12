import XCTest

#if os(macOS)
import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Finder copy, then Add from Clipboard (plan Task 2.4 Step 5).
/// Drags from Finder and Safari stay manual: XCUITest's drag does not leave
/// the source app, and raw mouse events need the runner to hold the
/// Accessibility permission (2026-12-11). This test drives Finder and takes
/// over the screen while it runs.
@MainActor
final class MacClipboardUITests: XCTestCase {
    private var folder: URL!
    private var finder: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TuckedClipboardFixtures-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Self.pngData().write(to: folder.appendingPathComponent("clipboard-fixture.png"))
        finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
    }

    override func tearDown() async throws {
        // Close only the fixture window, by its own close button.
        let window = finderWindow
        if window.exists { window.buttons[XCUIIdentifierCloseWindow].click() }
        try? FileManager.default.removeItem(at: folder)
    }

    /// A Finder copy puts the file URL and its icon on the pasteboard.
    /// Add from Clipboard must save the file, not the icon.
    func testFinderCopyThenAddFromClipboardSavesFile() {
        let app = XCUIApplication.tucked()
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        NSWorkspace.shared.open(folder)
        XCTAssertTrue(finderWindow.waitForExistence(timeout: 5), finder.debugDescription)
        finder.activate()
        // List view: column view scrolls after a click and moves the rows.
        finder.typeKey("2", modifierFlags: .command)
        let file = finderItem("clipboard-fixture.png")
        XCTAssertTrue(file.waitForExistence(timeout: 5), finder.debugDescription)
        file.click()
        finder.typeKey("c", modifierFlags: .command)

        app.activate()
        let menu = app.descendants(matching: .any).matching(identifier: "library.addMenu").firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.click()
        menu.descendants(matching: .menuItem)["Add from Clipboard"].click()
        let saved = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH 'bookmark.' AND label BEGINSWITH 'Image —'"
        )).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 5), app.debugDescription)

        // Open it so the capture shows the saved pixels: a red fixture, not an icon.
        saved.click()
        XCTAssertTrue(app.descendants(matching: .any)["imageViewer"].waitForExistence(timeout: 3))
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = "Clipboard image opened"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.buttons["Done"].click()
    }

    private var finderWindow: XCUIElement {
        finder.windows.matching(NSPredicate(format: "title BEGINSWITH 'TuckedClipboardFixtures'")).firstMatch
    }

    /// The file's row. The name also shows in Finder's preview pane and path
    /// bar, both below the rows, so take the topmost match.
    private func finderItem(_ name: String) -> XCUIElement {
        let matches = finderWindow.descendants(matching: .any)
            .matching(NSPredicate(format: "title == %@ OR label == %@ OR value == %@", name, name, name))
        guard matches.firstMatch.waitForExistence(timeout: 5) else { return matches.firstMatch }
        return matches.allElementsBoundByIndex
            .filter { $0.frame.height > 0 }
            .min { $0.frame.minY < $1.frame.minY } ?? matches.firstMatch
    }

    private static func pngData() throws -> Data {
        let width = 400, height = 300
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        context.setFillColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        CGImageDestinationFinalize(destination)
        return data as Data
    }
}
#endif
