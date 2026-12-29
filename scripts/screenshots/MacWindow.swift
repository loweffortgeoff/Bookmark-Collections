// Launch a separate process and capture only its library window, including its attached sheet.
import AppKit

@main
struct MacWindow {
    @MainActor
    static func main() async {
        do {
            try await captureWindow()
        } catch {
            FileHandle.standardError.write(Data("Mac screenshot verification or launch failed: \(error)\n".utf8))
            exit(1)
        }
    }

    private static let identifier = "com.loweffortapps.BookmarkCollections.Screenshots"

    private static func verify(_ app: URL) throws {
        let name = "Tucked Screenshots"
        let contents = app.appendingPathComponent("Contents")
        let scheme = "com.loweffortapps.tucked.screenshots"
        guard let bundle = Bundle(url: app), bundle.bundleIdentifier == identifier,
              bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String == name,
              bundle.executableURL?.lastPathComponent == name,
              let types = bundle.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
              types.count == 1, types[0]["CFBundleURLSchemes"] as? [String] == [scheme],
              let files = FileManager.default.enumerator(atPath: contents.path)?.allObjects as? [String],
              !files.contains(where: { $0.hasSuffix(".appex") || $0.hasSuffix(".appintents") }),
              files.contains("Resources/Capture.json"), files.contains("Resources/Previews.plist")
        else { throw CocoaError(.executableLoad) }

        func codesign(_ arguments: [String]) throws -> Data {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
            process.arguments = arguments + [app.path]
            let pipe = Pipe()
            process.standardOutput = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
            return data
        }
        _ = try codesign(["--verify", "--strict", "--deep", "-R=identifier \"\(identifier)\""])
        let data = try codesign(["-d", "--entitlements", "-", "--xml"])
        let entitlements = try PropertyListSerialization.propertyList(from: data, format: nil)
        let sandbox = "com.apple.security.app-sandbox"
        let selected = "com.apple.security.files.user-selected.read-write"
        let allowed = [sandbox, selected, "com.apple.security.network.client", "com.apple.security.get-task-allow"]
        guard let flags = entitlements as? [String: Bool], flags[sandbox] == true, flags[selected] == true,
              Set(flags.keys).isSubset(of: allowed) else { throw CocoaError(.executableLoad) }
    }

    @MainActor
    private static func captureWindow() async throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else { throw CocoaError(.fileReadInvalidFileName) }
        let app = URL(fileURLWithPath: args[1]).resolvingSymlinksInPath()
        if args[2] == "--stop" {
            for process in NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                where process.bundleURL?.resolvingSymlinksInPath() == app {
                guard process.terminate() else { throw CocoaError(.executableLoad) }
                for _ in 0..<50 where !process.isTerminated {
                    try await Task.sleep(for: .milliseconds(100))
                }
                guard process.isTerminated else { throw CocoaError(.executableLoad) }
            }
            return
        }
        try verify(app)
        if args[2] == "--verify" { return }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty else {
            throw CocoaError(.executableLoad)
        }
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.arguments = Array(args.dropFirst(3))
        let running = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
        guard running.bundleURL?.resolvingSymlinksInPath() == app, running.bundleIdentifier == identifier else {
            throw CocoaError(.executableLoad)
        }
        func reopen() async throws {
            guard !running.isTerminated else { throw CocoaError(.executableLoad) }
            let reopened = try await NSWorkspace.shared.openApplication(at: app, configuration: .init())
            guard reopened.processIdentifier == running.processIdentifier,
                  reopened.bundleURL?.resolvingSymlinksInPath() == app,
                  reopened.bundleIdentifier == identifier else { throw CocoaError(.executableLoad) }
        }
        if args[2] == "--setup" {
            try await Task.sleep(for: .seconds(2))
            try await reopen()
            print("Verified \(app.path) (PID \(running.processIdentifier))")
            return
        }
        defer { running.terminate() }
        for attempt in 0..<40 {
            try await Task.sleep(for: .milliseconds(500))
            if running.isTerminated { break }
            // A menu-bar launch can leave the library closed. Send a reopen event.
            if attempt == 4 {
                try await reopen()
            }
            let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
            let owned = windows?.filter { $0["kCGWindowOwnerPID"] as? Int32 == running.processIdentifier } ?? []
            guard let window = owned.first(where: {
                guard let bounds = $0["kCGWindowBounds"] as? [String: Any] else { return false }
                return bounds["Width"] as? Int == 1760 && bounds["Height"] as? Int == 1100
            }), let id = window["kCGWindowNumber"] as? Int else { continue }
            try await Task.sleep(for: .seconds(4))
            // An inactive window dims the toolbar and loses the blue sidebar selection.
            if !running.isActive {
                try await reopen()
                try await Task.sleep(for: .milliseconds(800))
            }
            guard running.isActive, !running.isTerminated else { continue }
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-o", "-l", String(id), args[2]]
            try capture.run()
            capture.waitUntilExit()
            if capture.terminationStatus == 0, running.isActive { return }
            if !running.isActive { continue }
            break
        }
        throw CocoaError(.fileWriteUnknown)
    }
}
