import Foundation

/// A navigation request from a widget or control. Compiled into the app and
/// the widget extension. It carries only an action name and, for a
/// bookmark, its UUID: never a URL, title, or other content.
///
/// URL form: `com.loweffortapps.tucked://route/v1/search`,
/// `com.loweffortapps.tucked://route/v1/open`, and
/// `com.loweffortapps.tucked://route/v1/bookmark/<UUID>`. Any URL can be
/// sent by any app, so the parser accepts only these exact shapes, and a
/// route grants nothing: the app checks the live library before it acts.
enum TuckedRoute: Equatable, Sendable {
    case action(TuckedControlTarget)
    case bookmark(UUID)
    case openLibrary
    case recent, favorites, forgotten, collection(UUID)

    static let scheme = "com.loweffortapps.tucked"
    private static let host = "route"
    private static let version = "v1"

    var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        switch self {
        case let .action(target):
            components.path = "/\(Self.version)/\(target.rawValue)"
        case let .bookmark(id):
            components.path = "/\(Self.version)/bookmark/\(id.uuidString)"
        case .recent, .favorites, .forgotten:
            components.path = "/\(Self.version)/source/\(actionName)"
        case let .collection(id):
            components.path = "/\(Self.version)/collection/\(id.uuidString)"
        case .openLibrary:
            components.path = "/\(Self.version)/open"
        }
        return components.url!
    }

    /// Nil for anything that is not exactly a route this version builds.
    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == Self.scheme,
              components.host == Self.host,
              components.user == nil, components.password == nil, components.port == nil,
              components.query == nil, components.fragment == nil else { return nil }
        let parts = components.path.split(separator: "/", omittingEmptySubsequences: false)
        // A leading "/" gives an empty first part. Empty parts elsewhere
        // ("//", a trailing "/") are rejected by the exact shapes below.
        guard parts.first == "", parts.count >= 3, parts[1] == Self.version else { return nil }
        switch (parts[2], parts.count) {
        case ("open", 3):
            self = .openLibrary
        case let (name, 3):
            guard let target = TuckedControlTarget(rawValue: String(name)) else { return nil }
            self = .action(target)
        case ("source", 4):
            switch parts[3] {
            case "recent": self = .recent
            case "favorites": self = .favorites
            case "forgotten": self = .forgotten
            default: return nil
            }
        case ("collection", 4):
            guard let id = UUID(uuidString: String(parts[3])) else { return nil }
            self = .collection(id)
        case ("bookmark", 4):
            let raw = String(parts[3])
            // Canonical form only: the uppercase string `UUID` produces.
            guard let id = UUID(uuidString: raw), id.uuidString == raw else { return nil }
            self = .bookmark(id)
        default:
            return nil
        }
        guard url.absoluteString == self.url.absoluteString else { return nil }
    }

    /// For logs: the action without the bookmark id.
    var actionName: String {
        switch self {
        case let .action(target): target.rawValue
        case .recent: "recent"
        case .favorites: "favorites"
        case .forgotten: "forgotten"
        case .collection: "collection"
        case .bookmark: "bookmark"
        case .openLibrary: "open"
        }
    }
}
