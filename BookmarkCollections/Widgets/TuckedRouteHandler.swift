import Foundation
#if os(macOS)
import AppKit
#endif

/// App-side entry for widget and control routes. Every route ends up as one
/// `.route` request in `MenuBarRouter.shared`. The library window admits it
/// only when its scene is active and nothing blocks it (see LibraryRootView).
@MainActor
enum TuckedRouteHandler {
    /// A control's `OpenTuckedIntent` ran in the app.
    static func handle(_ route: TuckedRoute, source: String) {
        #if os(macOS)
        // The library window may be closed, and only the URL path makes
        // SwiftUI reopen it. Send the route through that path once, rather
        // than enqueueing here as well.
        RouteTrace.log("app-perform-forward-url", action: route.actionName, source: source)
        NSWorkspace.shared.open(route.url)
        #else
        enqueue(route, source: source)
        #endif
    }

    /// A widget link or `widgetURL` opened Tucked. `libraryAvailable` is
    /// false when the store failed to open: the failure screen shows and
    /// nothing is left pending to fire later.
    static func handle(url: URL, libraryAvailable: Bool) {
        guard url.scheme == TuckedRoute.scheme else { return }
        guard let route = TuckedRoute(url: url) else {
            RouteTrace.log("invalid", source: "url")
            return
        }
        guard libraryAvailable else {
            RouteTrace.log("store-unavailable", action: route.actionName, source: "url")
            return
        }
        enqueue(route, source: "url")
    }

    private static func enqueue(_ route: TuckedRoute, source: String) {
        let delivery = UUID()
        if case let .route(_, previous)? = MenuBarRouter.shared.pending {
            RouteTrace.log("superseded", delivery: previous)
        }
        RouteTrace.log("enqueued", delivery: delivery, action: route.actionName, source: source)
        MenuBarRouter.shared.request(.route(route, delivery: delivery))
        #if os(macOS)
        NSApplication.shared.activate(ignoringOtherApps: true)
        #endif
    }
}
