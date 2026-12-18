import Combine
import Foundation
import OSLog
import SwiftData
import UniformTypeIdentifiers

private let shareSaveLogger = Logger(
    subsystem: "com.loweffortapps.BookmarkCollections",
    category: "ShareSave"
)

struct ShareCapture: Equatable {
    var kind: Bookmark.Kind = .link
    let urlString: String
    var suggestedTitle: String?
    var faviconData: Data?
    var previewImageData: Data?
    var metadataWasFetched = false
    var preserveOrganization = false
    var snippetBody = ""
}

enum ShareCaptureState: Equatable {
    case idle
    case loading
    case ready
    case saving
    case saved
    case failed(String)
}

enum ShareFailureReason: Equatable {
    case unsupportedInput
    case limitReached
    case saveFailed
}

enum ShareCaptureError: Error {
    case missingImageData
}

@MainActor
final class ShareCaptureModel: ObservableObject {
    typealias SaveAction = @MainActor (ShareCapture, UUID?, Bool) throws -> SaveResult

    @Published private(set) var state: ShareCaptureState = .idle
    @Published private(set) var capture: ShareCapture?
    @Published private(set) var failureReason: ShareFailureReason?
    /// Set when the shared link is already saved (active or Recently Deleted).
    @Published private(set) var existingMatch: ExistingLinkMatch?
    let collections: [BookmarkCollection]
    @Published var selectedCollectionID: UUID?
    @Published var isFavorite = false

    private var lookup: ((String) throws -> Bookmark?)?
    private var loadID = UUID()
    private var existingLookupFailed = false
    private let saveAction: SaveAction
    private let metadataProvider: (any MetadataProviding)?
    private let onComplete: () -> Void

    init(
        context: ModelContext,
        metadataProvider: (any MetadataProviding)? = nil,
        onComplete: @escaping () -> Void
    ) {
        collections = (try? context.fetch(
            FetchDescriptor<BookmarkCollection>(sortBy: [SortDescriptor(\BookmarkCollection.sortPosition)])
        )) ?? []
        saveAction = { capture, collectionID, favorite in
            let collection = try context.fetch(FetchDescriptor<BookmarkCollection>())
                .first(where: { $0.id == collectionID })
            if capture.kind == .text {
                return .created(try BookmarkRepository(context: context).saveSnippet(
                    body: capture.snippetBody,
                    sourceURL: capture.urlString,
                    collection: collection,
                    favorite: favorite
                ))
            }
            if capture.kind == .image {
                guard let data = capture.previewImageData else {
                    throw ShareCaptureError.missingImageData
                }
                // saveImage swaps an empty or system-generated name for "Image — <date> at <time>".
                let bookmark = try BookmarkRepository(context: context).saveImage(
                    data: data,
                    title: capture.suggestedTitle ?? "",
                    collection: collection,
                    favorite: favorite
                )
                return .created(bookmark)
            }
            return try BookmarkRepository(context: context).saveSharedLink(
                url: capture.urlString, collection: collection, favorite: favorite,
                preserveOrganization: capture.preserveOrganization,
                suggestedTitle: capture.suggestedTitle,
                faviconData: capture.faviconData,
                previewImageData: capture.previewImageData,
                metadataWasFetched: capture.metadataWasFetched
            )
        }
        lookup = { try BookmarkRepository(context: context).sharedLinkMatch(url: $0) }
        self.metadataProvider = metadataProvider
        self.onComplete = onComplete
    }

    init(
        collections: [BookmarkCollection],
        saveAction: @escaping SaveAction,
        lookup: ((String) throws -> Bookmark?)? = nil,
        metadataProvider: (any MetadataProviding)? = nil,
        onComplete: @escaping () -> Void
    ) {
        self.collections = collections
        self.saveAction = saveAction
        self.lookup = lookup
        self.metadataProvider = metadataProvider
        self.onComplete = onComplete
    }

    func load(from providers: [NSItemProvider]) async {
        let item = NSExtensionItem()
        item.attachments = providers
        await load(items: [item])
    }

    func load(items: [NSExtensionItem]) async {
        let requestID = UUID()
        loadID = requestID
        state = .loading
        failureReason = nil
        existingLookupFailed = false
        capture = nil
        existingMatch = nil
        selectedCollectionID = nil
        isFavorite = false

        var loaded: ShareCapture?
        for item in items {
            let candidate = await capture(from: item)
            guard loadID == requestID else { return }
            if candidate?.kind == .text {
                loaded = candidate
                break
            }
            if loaded == nil { loaded = candidate }
        }
        guard loadID == requestID else { return }
        if let loaded {
            capture = loaded
            if loaded.kind == .link {
                fetchMetadata(for: loaded)
            }
            loadExistingOrganization()
        } else {
            let types = items.flatMap { $0.attachments ?? [] }.flatMap(\.registeredTypeIdentifiers).joined(separator: ", ")
            shareSaveLogger.notice("Nothing to save in the shared item. Types: \(types, privacy: .public)")
            failureReason = .unsupportedInput
            state = .failed("Share a web link, an image, or text.")
        }
    }

    func quickSave(from providers: [NSItemProvider]) async {
        let item = NSExtensionItem()
        item.attachments = providers
        await quickSave(items: [item])
    }

    func quickSave(items: [NSExtensionItem]) async {
        await load(items: items)
        guard state == .ready else { return }
        capture?.preserveOrganization = true
        save(collectionID: nil, favorite: false)
    }

    func save(collectionID: UUID?, favorite: Bool) {
        guard let capture else {
            failureReason = .unsupportedInput
            state = .failed("Load a valid web link, image, or text before saving.")
            return
        }
        // Retry the saved-value lookup first. Saving the form's defaults now
        // would clear the existing link's collection and Favorite.
        guard !existingLookupFailed else {
            loadExistingOrganization()
            return
        }

        state = .saving
        failureReason = nil
        do {
            _ = try saveAction(capture, collectionID, favorite)
            state = .saved
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                CFNotificationName(ModelContainerFactory.shareSaved as CFString), nil, nil, true
            )
            onComplete()
        } catch let error as BookmarkRepository.LimitError where error == .limitReached {
            shareSaveLogger.notice("Save blocked by the free bookmark limit")
            failureReason = .limitReached
            state = .failed("Your 10 free bookmarks are used, so this wasn’t saved. Open Tucked and choose Settings, then Unlock Tucked for Life, to save more.")
        } catch {
            shareSaveLogger.error("""
                Save failed: \(ShareStorageDiagnostics.logSummary(for: error), privacy: .public) \
                detail: \(String(reflecting: error), privacy: .private)
                """)
            failureReason = .saveFailed
            state = .failed("The bookmark wasn’t saved. Check storage access and try again.")
        }
    }

    #if os(macOS)
    func openContainingApp(
        using open: () async throws -> Void,
        onCancel: () -> Void
    ) async {
        guard failureReason == .limitReached else { return }
        do {
            try await open()
            onCancel()
        } catch {
            state = .failed("Tucked could not be opened. Open it from Applications, then share again.")
        }
    }
    #endif

    private func loadExistingOrganization() {
        guard let capture else { return }
        do {
            if capture.kind == .link, let existing = try lookup?(capture.urlString) {
                selectedCollectionID = existing.collection?.id
                isFavorite = existing.isFavorite
                existingMatch = ExistingLinkMatch(bookmark: existing)
            } else {
                existingMatch = nil
            }
            existingLookupFailed = false
            failureReason = nil
            state = .ready
        } catch {
            shareSaveLogger.error("""
                Existing-link lookup failed: \(ShareStorageDiagnostics.logSummary(for: error), privacy: .public)
                """)
            existingLookupFailed = true
            failureReason = .saveFailed
            state = .failed("The bookmark could not be loaded. Check storage access and try again.")
        }
    }

    private func firstURL(from providers: [NSItemProvider]) async -> ShareCapture? {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            guard let value = await urlString(from: provider),
                  let normalized = try? NormalizedURL(value) else {
                continue
            }
            return ShareCapture(
                urlString: normalized.url.absoluteString,
                suggestedTitle: provider.suggestedName,
                faviconData: nil,
                previewImageData: nil
            )
        }
        return nil
    }

    private func urlString(from provider: NSItemProvider) async -> String? {
        if provider.canLoadObject(ofClass: NSURL.self),
           let url = await withCheckedContinuation({ (continuation: CheckedContinuation<URL?, Never>) in
               provider.loadObject(ofClass: NSURL.self) { object, _ in
                   continuation.resume(returning: (object as? NSURL).map { $0 as URL })
               }
           }) {
            return url.absoluteString
        }
        if let item = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier),
           let value = urlString(from: item) {
            return value
        }
        if let data = await withCheckedContinuation({ continuation in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.url.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }) {
            return String(data: data, encoding: .utf8)
        }
        return nil
    }

    private func capture(from item: NSExtensionItem) async -> ShareCapture? {
        let providers = item.attachments ?? []
        let directURL = await firstURL(from: providers)
        if directURL == nil, let image = await firstImage(from: providers) {
            return image
        }
        let text = await textRepresentations(from: providers)
        let contentText = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let contentURL = bareWebURL(in: contentText)
        let sourceURL = directURL?.urlString ?? contentURL ?? text.url

        // A URL-only Safari share uses content text for the page title.
        // Selected text arrives as a text attachment; hosts without attachments
        // can supply their selection directly as content text.
        let body = text.body ?? (sourceURL == nil && !contentText.isEmpty ? contentText : nil)
        if let body {
            return ShareCapture(kind: .text, urlString: sourceURL ?? "", snippetBody: body)
        }
        if let directURL { return directURL }
        if let value = contentURL ?? text.url {
            return ShareCapture(urlString: value)
        }
        return nil
    }

    private func textRepresentations(from providers: [NSItemProvider]) async -> (body: String?, url: String?) {
        var body: String?
        var url: String?
        let textTypes = [UTType.plainText.identifier, UTType.text.identifier]
        for provider in providers where !provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            for typeIdentifier in textTypes where provider.hasItemConformingToTypeIdentifier(typeIdentifier) {
                guard let item = try? await provider.loadItem(forTypeIdentifier: typeIdentifier),
                      let value = text(from: item)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !value.isEmpty else { continue }
                if let bareURL = bareWebURL(in: value) {
                    if url == nil { url = bareURL }
                } else if body == nil {
                    body = value
                }
                break
            }
        }
        return (body, url)
    }

    private func bareWebURL(in text: String) -> String? {
        guard !text.isEmpty,
              text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let normalized = try? NormalizedURL(text) else { return nil }
        return normalized.url.absoluteString
    }

    private func firstImage(from providers: [NSItemProvider]) async -> ShareCapture? {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            let data: Data? = await withCheckedContinuation { continuation in
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    continuation.resume(returning: data)
                }
            }
            guard let data, ImageDownsampler.isValidImage(data) else { continue }
            return ShareCapture(
                kind: .image,
                urlString: "",
                suggestedTitle: provider.suggestedName,
                faviconData: nil,
                previewImageData: ImageDownsampler.downsampleForStorage(data)
            )
        }
        return nil
    }

    private func urlString(from item: NSSecureCoding) -> String? {
        if let url = item as? URL { return url.absoluteString }
        if let url = item as? NSURL { return url.absoluteString }
        if let string = item as? String { return string }
        if let string = item as? NSString { return string as String }
        if let data = item as? Data { return String(data: data, encoding: .utf8) }
        return nil
    }

    private func text(from item: NSSecureCoding) -> String? {
        if let string = item as? String { return string }
        if let string = item as? NSString { return string as String }
        if let data = item as? Data { return String(data: data, encoding: .utf8) }
        return nil
    }

    private func fetchMetadata(for loaded: ShareCapture) {
        guard let metadataProvider,
              let url = URL(string: loaded.urlString) else { return }

        let requestID = loadID
        Task { [weak self] in
            guard let metadata = try? await metadataProvider.metadata(for: url),
                  self?.loadID == requestID,
                  var capture = self?.capture,
                  capture.urlString == loaded.urlString else { return }
            capture.metadataWasFetched = true
            capture.suggestedTitle = metadata.title ?? capture.suggestedTitle
            capture.faviconData = metadata.faviconData
            capture.previewImageData = metadata.previewImageData
            self?.capture = capture
        }
    }
}
