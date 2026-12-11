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
}
