import Foundation
import OSLog

/// Debug-only trace of a widget or control route, compiled into the app and
/// the widget extension. Each line names the process, so the log shows which
/// executable received the action. Never logs URLs, titles, or content.
enum RouteTrace {
    #if DEBUG
    private static let logger = Logger(subsystem: "com.loweffortapps.BookmarkCollections", category: "WidgetRoute")
    #endif

    static func log(_ event: String, delivery: UUID? = nil, action: String? = nil, source: String? = nil) {
        #if DEBUG
        let process = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let deliveryText = delivery.map { String($0.uuidString.prefix(8)) } ?? "-"
        logger.notice("""
            route \(event, privacy: .public) delivery=\(deliveryText, privacy: .public) \
            action=\(action ?? "-", privacy: .public) source=\(source ?? "-", privacy: .public) \
            process=\(process, privacy: .public) pid=\(ProcessInfo.processInfo.processIdentifier, privacy: .public)
            """)
        #endif
    }
}
