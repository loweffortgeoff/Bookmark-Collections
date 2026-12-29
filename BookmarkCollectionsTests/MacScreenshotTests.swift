#if TUCKED_MAC_SCREENSHOTS
import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class MacScreenshotTests: XCTestCase {
    func testDirectAndScriptLaunch() async throws {
        for args in [[], ["-ui-testing"], ["-ui-testing", "-storekit-audit"]] {
            let runtime = AppRuntimeConfiguration(arguments: args, environment: [:])
            XCTAssertTrue(runtime.usesInMemoryStore)
            XCTAssertFalse(runtime.usesCloudKit)
            let container = try ModelContainerFactory.make(
                inMemory: runtime.usesInMemoryStore, cloudKit: runtime.usesCloudKit
            )
            let context = container.mainContext
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Bookmark>()), 0)
            try ScreenshotFixture.seedIfEmpty(context)
            let items = try context.fetch(FetchDescriptor<Bookmark>())
            XCTAssertEqual(items.count, 32)
            XCTAssertEqual(items.filter(\.isFavorite).count, 10)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<BookmarkCollection>()), 4)
            XCTAssertTrue(items.allSatisfy { $0.deletedAt == nil })
            XCTAssertTrue(items.filter { !$0.urlString.isEmpty }.allSatisfy {
                $0.metadataState == .ready && $0.previewImageData != nil
            })
            context.delete(try XCTUnwrap(items.first))
            try context.save()
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Bookmark>()), 31)

            PurchaseAccess.setUnlocked(true)
            PurchaseAccess.setProductAvailable(true)
            XCTAssertFalse(PurchaseAccess.isUnlocked)
            XCTAssertFalse(PurchaseAccess.isProductAvailable)
            XCTAssertFalse(PaywallConfiguration.isEnabled)
            let store = BookmarkCollections.Storefront(arguments: args)
            await store.load()
            await store.restorePurchases()
            XCTAssertNil(store.product)
            XCTAssertNil(store.errorMessage)
            XCTAssertFalse(store.isUnlocked)
        }
    }

    func testSettingsRefreshSkipsAccount() async {
        let monitor = SyncHealthMonitor(loadAccountStatus: {
            XCTFail("Screenshot Settings must not query iCloud")
            return .available
        })
        monitor.start()
        await monitor.refresh()
    }
}
#endif
