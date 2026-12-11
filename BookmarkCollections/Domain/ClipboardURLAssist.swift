import Foundation
import UniformTypeIdentifiers

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Finds a copied web address for Add Link. URLs only: plain text and
/// snippets are never offered. Pattern detection runs before any read so
/// non-URL clipboard content never triggers a paste prompt.
enum ClipboardURLAssist {
    /// The clipboard text as a cleaned web address, or nil when it is not
    /// exactly one http(s) address (prose that merely contains a URL is nil).
    static func validWebURL(from raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        let candidate = NormalizedURL.userEntered(trimmed)
        guard (try? NormalizedURL(candidate)) != nil else { return nil }
        return candidate
    }

    /// What Add from Clipboard saves. A valid web URL wins over an image.
    enum ClipboardContent: Equatable {
        case link(String)
        case image(Data)
        case none
    }

    static func classify(urlString: String?, imageData: Data?) -> ClipboardContent {
        if let url = validWebURL(from: urlString) { return .link(url) }
        if let imageData, ImageDownsampler.isValidImage(imageData) { return .image(imageData) }
        return .none
    }

    /// Direct read for the explicit Add from Clipboard menu item. On iOS the
    /// system paste prompt is expected, as for the Quick Action. Unlike the
    /// passive reads, it is not suppressed under UI testing: no test taps it,
    /// and the seeded simulator check needs it (spec §5.2).
    static func readForAddFromClipboard() -> ClipboardContent {
        #if os(macOS)
        let pasteboard = NSPasteboard.general
        var text = pasteboard.string(forType: .string)
        // A Finder copy carries the file's URL, its icon and its name as text.
        // Use the file, never the icon, and never the name: "shot.png" would
        // pass as the link https://shot.png.
        let imageData: Data?
        if let fileURL = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])?.first as? URL {
            text = nil
            let isImage = UTType(filenameExtension: fileURL.pathExtension)?.conforms(to: .image) == true
            imageData = isImage ? try? Data(contentsOf: fileURL) : nil
        } else {
            imageData = pasteboard.types?
                .first { UTType($0.rawValue)?.conforms(to: .image) == true }
                .flatMap { pasteboard.data(forType: $0) }
        }
        return classify(urlString: text, imageData: imageData)
        #else
        let pasteboard = UIPasteboard.general
        let text = pasteboard.string ?? pasteboard.url?.absoluteString
        // Raw bytes, so the stored image keeps its orientation and is
        // encoded once.
        let imageData = pasteboard.types
            .first { UTType($0)?.conforms(to: .image) == true }
            .flatMap { pasteboard.data(forPasteboardType: $0) }
        return classify(urlString: text, imageData: imageData)
        #endif
    }

    nonisolated static var defaultIsUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-ui-testing")
    }

    #if os(macOS)
    /// Reads the clipboard only when it probably holds a web URL (macOS 15.4+).
    static func currentClipboardURL(isUITesting: Bool = defaultIsUITesting) async -> String? {
        guard !isUITesting else { return nil }
        guard #available(macOS 15.4, *) else { return nil }
        let pasteboard = NSPasteboard.general
        guard let patterns = try? await pasteboard.detectedPatterns(for: [\.probableWebURL]),
              patterns.contains(\NSPasteboard.DetectedValues.probableWebURL) else { return nil }
        return validWebURL(from: pasteboard.string(forType: .string))
    }
    #else
    /// True when the clipboard probably holds a web URL. Shows no paste banner.
    static func clipboardHasProbableWebURL(isUITesting: Bool = defaultIsUITesting) async -> Bool {
        guard !isUITesting, UIPasteboard.general.hasStrings else { return false }
        guard let patterns = try? await UIPasteboard.general.detectedPatterns(for: [\.probableWebURL]) else {
            return false
        }
        return patterns.contains(\UIPasteboard.DetectedValues.probableWebURL)
    }

    /// Direct read for the explicit "Save from Clipboard" Quick Action. The
    /// system paste prompt is accepted here because the person asked for it.
    static func readClipboardURLForExplicitAction(isUITesting: Bool = defaultIsUITesting) -> String? {
        guard !isUITesting else { return nil }
        return validWebURL(from: UIPasteboard.general.string)
    }
    #endif
}
