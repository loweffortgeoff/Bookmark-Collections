import Foundation
import Vision

/// On-device text recognition for image bookmarks. App-only; never included
/// in the Share Extension target.
enum ImageTextRecognizer {
    /// Recognizes text in encoded image bytes using Vision's accurate model.
    /// Returns lines joined with `\n`, or `""` when no text is found or the
    /// image cannot be read.
    static func recognizeText(in data: Data) async -> String {
        guard !data.isEmpty else { return "" }
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        do {
            let observations = try await request.perform(on: data)
            let lines = observations.compactMap { observation in
                observation.topCandidates(1).first?.string
            }
            return lines.joined(separator: "\n")
        } catch {
            return ""
        }
    }

    /// Returns HTTP and HTTPS links found in `text`, de-duplicated by
    /// normalized URL in reading order. Bare domains without an explicit scheme
    /// are upgraded to `https://` to match `NormalizedURL.userEntered`.
    /// Non-web schemes such as `mailto:` are excluded.
    static func webLinks(in text: String) -> [String] {
        guard !text.isEmpty,
              let detector = try? NSDataDetector(
                  types: NSTextCheckingResult.CheckingType.link.rawValue
              ) else {
            return []
        }
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<String>()
        var links: [String] = []
        for match in detector.matches(in: text, options: [], range: range) {
            guard let url = match.url,
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = url.host(), !host.isEmpty else {
                continue
            }
            let raw = Range(match.range, in: text).map { String(text[$0]) } ?? ""
            let hasExplicitScheme = raw.lowercased().hasPrefix("http://")
                || raw.lowercased().hasPrefix("https://")
            let link: String
            if hasExplicitScheme {
                link = url.absoluteString
            } else if var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                components.scheme = "https"
                link = components.string ?? url.absoluteString
            } else {
                link = url.absoluteString
            }
            let dedupeKey = (try? NormalizedURL(link).string) ?? link.lowercased()
            if seen.insert(dedupeKey).inserted {
                links.append(link)
            }
        }
        return links
    }
}
