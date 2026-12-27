// Launch a separate process and capture only its library window, including its attached sheet.
import AppKit

@main
struct MacWindow {
    @MainActor
    static func main() async {
        do {
            try await captureWindow()
        } catch {
            FileHandle.standardError.write(Data("Mac window capture failed: \(error)\n".utf8))
            exit(1)
        }
    }

    @MainActor
    private static func captureWindow() async throws {
        let args = CommandLine.arguments
        let app = URL(fileURLWithPath: args[1]).resolvingSymlinksInPath()
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.arguments = Array(args.dropFirst(3))
        let running = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
        guard running.bundleURL?.resolvingSymlinksInPath() == app,
              running.bundleIdentifier == "com.loweffortapps.BookmarkCollections.Testing" else {
            throw CocoaError(.executableLoad)
        }
        defer { running.terminate() }
        for attempt in 0..<40 {
            try await Task.sleep(for: .milliseconds(500))
            if running.isTerminated { break }
            // A menu-bar launch can leave the library closed. Send a reopen event.
            if attempt == 4 {
                _ = try await NSWorkspace.shared.openApplication(at: app, configuration: .init())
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
                _ = try await NSWorkspace.shared.openApplication(at: app, configuration: .init())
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
