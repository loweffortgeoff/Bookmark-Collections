import Foundation

/// Extension-side half of `OpenTuckedIntent`. The widget extension has its
/// own copy of every type, so it cannot reach the app's router. If this
/// line appears in the trace, the control ran in the extension and the app
/// received nothing.
enum TuckedRouteHandler {
    @MainActor
    static func handle(_ route: TuckedRoute, source: String) {
        RouteTrace.log("extension-perform", action: route.actionName, source: source)
    }
}
