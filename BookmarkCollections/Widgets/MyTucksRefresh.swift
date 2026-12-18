import SwiftData
import WidgetKit
import Foundation

@MainActor
final class MyTucksRefresh {
    static let shared = MyTucksRefresh()
    private var pending: Task<Void, Never>?
    private var saveObserver: NSObjectProtocol?
    private let writer = Writer()

    func start() {
        guard saveObserver == nil else { return }
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { MyTucksRefresh.shared.schedule() }
        }
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in MyTucksRefresh.shared.schedule() }
            }, ModelContainerFactory.shareSaved as CFString, nil, .deliverImmediately
        )
        schedule()
    }

    func schedule() {
        guard saveObserver != nil, let container = LibraryStore.shared else { return }
        pending?.cancel()
        pending = Task {
            do {
                try await Task.sleep(for: .milliseconds(350))
                if try await writer.refresh(container) {
                    WidgetCenter.shared.reloadTimelines(ofKind: MyTucksCache.kind)
                }
            } catch {
                // A later activation retries. Never couple a save to cache availability.
            }
        }
    }

    private actor Writer {
        func refresh(_ container: ModelContainer) throws -> Bool {
            try Task.checkCancellation()
            guard let url = MyTucksCache.location else { return false }
            let context = ModelContext(container)
            let bookmarks = try context.fetch(FetchDescriptor<Bookmark>(predicate: #Predicate { $0.deletedAt == nil }))
            let folders = try context.fetch(FetchDescriptor<BookmarkCollection>())
            let cache = MyTucksCache.project(bookmarks, folders, now: .now)
            try Task.checkCancellation()
            try cache.publish(to: url)
            return true
        }
    }
}
