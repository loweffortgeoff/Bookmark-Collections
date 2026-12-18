import CoreSpotlight
import SwiftData
import SwiftUI

struct LibraryContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(MenuBarRouter.self) private var menuBarRouter

    var body: some View {
        LibraryRootView()
            // A Spotlight tap selects the bookmark in the library, for every
            // kind, links included (design item 14).
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
                      let id = UUID(uuidString: identifier) else { return }
                menuBarRouter.request(.focusBookmark(id))
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                SpotlightSync.shared.schedule()
                MyTucksRefresh.shared.schedule()
                let repository = BookmarkRepository(context: context)
                try? repository.reconcileDuplicates()
                _ = try? repository.repairSystemImageTitles()
                _ = try? repository.purgeExpiredDeleted()
                let enricher = MetadataEnricher(
                    context: context,
                    provider: LinkPresentationMetadataProvider()
                )
                try? await enricher.enrichPending(limit: 20, includePending: false)
            }
    }
}
