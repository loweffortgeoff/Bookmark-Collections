import SwiftData
import XCTest
@testable import BookmarkCollections

@MainActor
final class LibraryStoreTests: XCTestCase {
    func testSharedReturnsSameInstance() throws {
        let first = try XCTUnwrap(LibraryStore.shared)
        let second = try XCTUnwrap(LibraryStore.shared)

        XCTAssertTrue(first === second)
    }

    func testInjectedContainerWins() throws {
        let original = LibraryStore.shared
        addTeardownBlock { @MainActor in LibraryStore.makeForTesting(original) }
        let injected = try ModelContainerFactory.make(inMemory: true, cloudKit: false)

        LibraryStore.makeForTesting(injected)

        XCTAssertTrue(LibraryStore.shared === injected)
    }
}
