import AppIntents
import Foundation

/// The places a control can open. Compiled into the app and the widget
/// extension, as Apple requires for a control's `OpenIntent`.
enum TuckedControlTarget: String, AppEnum {
    case addLink, addPhotos, addScreenshots, newSnippet, search

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Tucked Action")
    static let caseDisplayRepresentations: [TuckedControlTarget: DisplayRepresentation] = [
        .addLink: DisplayRepresentation(title: "Add Link"),
        .addPhotos: DisplayRepresentation(title: "Add Photos"),
        .addScreenshots: DisplayRepresentation(title: "Add Screenshots"),
        .newSnippet: DisplayRepresentation(title: "New Snippet"),
        .search: DisplayRepresentation(title: "Search")
    ]

    var route: TuckedRoute { .action(self) }
}

/// The action behind the Tucked controls. The system brings Tucked forward
/// to run it. `TuckedRouteHandler` has one version per target: the app's
/// hands the route to the library, and the extension's only logs, so the
/// trace shows which process actually ran `perform()`.
struct OpenTuckedIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open in Tucked"
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    // Controls only: not a new Shortcuts action.
    static let isDiscoverable = false
    // iOS 18 / macOS 15 floor: supportedModes is 26+.
    static let openAppWhenRun = true

    @Parameter(title: "Action")
    var target: TuckedControlTarget

    init() {}

    init(target: TuckedControlTarget) {
        self.target = target
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        TuckedRouteHandler.handle(target.route, source: "control")
        return .result()
    }
}
