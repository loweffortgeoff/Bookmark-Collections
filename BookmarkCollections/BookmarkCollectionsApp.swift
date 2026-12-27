import SwiftData
import SwiftUI
import OSLog

#if os(macOS)
import AppKit
#else
import UIKit
#endif

private let libraryStorageLogger = Logger(
    subsystem: "com.loweffortapps.BookmarkCollections",
    category: "LibraryStorage"
)

@main
struct BookmarkCollectionsApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #elseif os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif
    // Hosted tests create their own storefront after configuring SKTestSession.
    // An earlier lookup here can bind the entire process to the Sandbox.
    @State private var storefront = Storefront(
        isUnitTestHost: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    )
    @State private var menuBarRouter = MenuBarRouter.shared
    @State private var syncHealth: SyncHealthMonitor
    #if os(macOS)
    @AppStorage(MenuBarPreference.showsItemKey) private var showsMenuBarItem = true
    #endif
    private let container: ModelContainer?

    init() {
        let runtime = AppRuntimeConfiguration()
        BookmarkLimit.freeBookmarkLimitOverride = runtime.freeBookmarkLimitOverride
        // Observe CloudKit mirroring events before the container opens so
        // launch-time sync activity is recorded.
        let monitor = SyncHealthMonitor()
        monitor.onRemoteImport = {
            SpotlightSync.shared.schedule()
            MyTucksRefresh.shared.schedule()
        }
        monitor.start()
        _syncHealth = State(initialValue: monitor)
        container = LibraryStore.shared
        if let container, runtime.isUITesting {
            UserDefaults.standard.removeObject(forKey: LibraryViewMode.storageKey)
            Self.seedUITestLibrary(in: container.mainContext)
        }
        if !runtime.usesInMemoryStore {
            SpotlightSync.shared.start()
            MyTucksRefresh.shared.start()
        }
    }

    var body: some Scene {
        #if os(macOS)
        // Single-instance window so the menu bar can reopen it after it is closed.
        Window("Tucked", id: LibraryWindow.id) {
            libraryContent
        }
        // Widget and control routes open (or reopen) this window.
        .handlesExternalEvents(matching: [TuckedRoute.scheme])
        .commands { BookmarkCommands(router: menuBarRouter) }

        MenuBarExtra("Tucked", systemImage: "bookmark", isInserted: $showsMenuBarItem) {
            MenuBarContent(router: menuBarRouter)
        }
        #else
        WindowGroup {
            libraryContent
        }
        .commands { EmptyCommands() }
        #endif
    }

    @ViewBuilder
    private var libraryContent: some View {
        Group {
            if let container {
                LibraryContentView()
                    .environment(storefront)
                    .environment(menuBarRouter)
                    .environment(syncHealth)
                    .modelContainer(container)
            } else {
                LibraryStoreFailureView()
            }
        }
        .tint(TuckedTheme.accent)
        .onOpenURL { url in
            TuckedRouteHandler.handle(url: url, libraryAvailable: container != nil)
        }
    }

    static func openLibrary(
        runtime: AppRuntimeConfiguration,
        makeContainer: () throws -> ModelContainer
    ) -> ModelContainer? {
        do {
            #if DEBUG
            if runtime.simulatesStoreOpenFailure {
                throw CocoaError(.fileReadUnknown)
            }
            #endif
            return try makeContainer()
        } catch {
            libraryStorageLogger.error("""
                Could not open library: \(ShareStorageDiagnostics.logSummary(for: error), privacy: .public) \
                detail: \(String(reflecting: error), privacy: .private)
                """)
            return nil
        }
    }

    @MainActor
    private static func seedUITestLibrary(in context: ModelContext) {
        let collection = BookmarkCollection(name: "Reading", sortPosition: 0)
        let active = Bookmark(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            urlString: "https://example.com/seeded-active",
            normalizedURLString: "https://example.com/seeded-active"
        )
        active.title = "Seeded Active"
        active.domain = "example.com"
        active.collection = collection
        active.isFavorite = true
        active.metadataState = .ready
        let deleted = Bookmark(
            urlString: "https://example.com/seeded-deleted",
            normalizedURLString: "https://example.com/seeded-deleted"
        )
        deleted.title = "Seeded Deleted"
        deleted.domain = "example.com"
        deleted.deletedAt = Date()
        deleted.metadataState = .ready
        context.insert(collection)
        if ProcessInfo.processInfo.arguments.contains("-repository-info-fixture") {
            active.urlString = "https://github.com/viticci/notesctl"
            active.normalizedURLString = active.urlString
            active.domain = "github.com"
            active.title = "viticci/notesctl: An Apple Notes CLI and MCP server for power users and AI agents. Read, search, and write notes from Terminal, Claude, Codex, Grok Build, and ChatGPT. (Not affiliated with Apple.)"
        }
        context.insert(active)
        context.insert(deleted)
        for preview in seededPreviewBookmarks() {
            context.insert(preview)
        }
        let image = Bookmark(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            urlString: "",
            normalizedURLString: ""
        )
        image.kind = .image
        image.title = "Seeded Image"
        image.metadataState = .ready
        image.previewImageData = solidPreviewData(width: 640, height: 480, red: 0.85, green: 0.60, blue: 0.20)
        let richInfo = ProcessInfo.processInfo.arguments.contains("-rich-info-fixture")
        image.recognizedText = richInfo ? "See https://example.org/recipe" : ""
        context.insert(image)
        let snippet = Bookmark(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            urlString: "",
            normalizedURLString: ""
        )
        snippet.kind = .text
        snippet.title = "Seeded Snippet"
        snippet.snippetBody = "The part of the article worth keeping, saved as text."
        if richInfo {
            snippet.snippetBody = String(repeating: snippet.snippetBody + "\n", count: 6) + "Final line"
        }
        snippet.metadataState = .ready
        context.insert(snippet)
        try? context.save()
    }

    /// Bookmarks whose preview images span portrait, wide, and square aspect
    /// ratios with mixed title lengths — the grid must render them at uniform
    /// card size.
    @MainActor
    private static func seededPreviewBookmarks() -> [Bookmark] {
        let variants: [(slug: String, title: String, width: CGFloat, height: CGFloat, tint: (Double, Double, Double))] = [
            ("seeded-portrait", "Portrait Preview With a Deliberately Long Two Line Title", 600, 900, (0.75, 0.30, 0.30)),
            ("seeded-wide", "Wide", 1200, 400, (0.30, 0.55, 0.75)),
            ("seeded-square", "Square Preview", 500, 500, (0.35, 0.65, 0.40)),
            ("seeded-landscape", "Landscape 16:9 Preview", 800, 450, (0.60, 0.45, 0.70))
        ]
        return variants.map { variant in
            let bookmark = Bookmark(
                urlString: "https://example.com/\(variant.slug)",
                normalizedURLString: "https://example.com/\(variant.slug)"
            )
            bookmark.title = variant.title
            bookmark.domain = "example.com"
            bookmark.metadataState = .ready
            bookmark.previewImageData = solidPreviewData(
                width: variant.width,
                height: variant.height,
                red: variant.tint.0,
                green: variant.tint.1,
                blue: variant.tint.2
            )
            return bookmark
        }
    }

    private static func solidPreviewData(width: CGFloat, height: CGFloat, red: Double, green: Double, blue: Double) -> Data? {
        #if os(macOS)
        let image = NSImage(size: .init(width: width, height: height), flipped: false) { rect in
            NSColor(red: red, green: green, blue: blue, alpha: 1).setFill()
            rect.fill()
            return true
        }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
        #else
        let renderer = UIGraphicsImageRenderer(size: .init(width: width, height: height))
        return renderer.pngData { context in
            UIColor(red: red, green: green, blue: blue, alpha: 1).setFill()
            context.fill(.init(x: 0, y: 0, width: width, height: height))
        }
        #endif
    }
}
