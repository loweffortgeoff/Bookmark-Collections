import SwiftData

/// The one library container per process. The app scene and every App Intent
/// read it, so an intent run never builds a second container.
enum LibraryStore {
    private enum State {
        case unopened
        case opened(ModelContainer?)
    }

    @MainActor private static var state = State.unopened

    /// Opens on first read from the launch arguments and environment, through
    /// the app's logged `openLibrary` path. A failed open stays nil; it is not
    /// retried on later reads.
    @MainActor static var shared: ModelContainer? {
        if case let .opened(container) = state { return container }
        let runtime = AppRuntimeConfiguration()
        let container = BookmarkCollectionsApp.openLibrary(runtime: runtime) {
            try ModelContainerFactory.make(
                inMemory: runtime.usesInMemoryStore,
                cloudKit: runtime.usesCloudKit
            )
        }
        state = .opened(container)
        return container
    }

    /// Replaces the shared container. Tests only.
    @MainActor static func makeForTesting(_ container: ModelContainer?) {
        state = .opened(container)
    }
}
