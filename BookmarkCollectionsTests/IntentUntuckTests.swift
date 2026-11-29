import SwiftData
import XCTest
@testable import BookmarkCollections

/// SplitMix64: a small, seeded generator so Surprise Me picks are repeatable.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@MainActor
final class IntentUntuckTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let day: TimeInterval = 24 * 60 * 60
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    override func setUp() async throws {
        container = try ModelContainerFactory.make(inMemory: true, cloudKit: false)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func library(now: Date) -> IntentLibrary {
        IntentLibrary(context: context, now: now, calendar: calendar)
    }

    // MARK: - Forgotten

    func testForgottenUsesThirtyDayRule() throws {
        let now = date(2026, 11, 29)
        let old = insert("old", createdAt: now.addingTimeInterval(-31 * day))
        let older = insert("older", createdAt: now.addingTimeInterval(-60 * day))
        let opened = insert("opened", createdAt: now.addingTimeInterval(-31 * day))
        opened.lastOpenedAt = now.addingTimeInterval(-day)
        _ = insert("young", createdAt: now.addingTimeInterval(-29 * day))
        let deleted = insert("deleted", createdAt: now.addingTimeInterval(-90 * day))
        deleted.deletedAt = now
        try context.save()

        let forgotten = library(now: now).forgotten(limit: 10)

        // Oldest first.
        XCTAssertEqual(forgotten.map(\.id), [older.id, old.id])
        XCTAssertEqual(library(now: now).forgotten(limit: 1).map(\.id), [older.id])
    }

    // MARK: - Surprise

    func testSurpriseIsDeterministicWithSeededGenerator() throws {
        let now = date(2026, 11, 29)
        for index in 0..<10 {
            insert("item-\(index)", createdAt: now.addingTimeInterval(-Double(index) * day))
        }
        try context.save()

        var first = SeededGenerator(state: 42)
        var second = SeededGenerator(state: 42)
        let picksA = (0..<5).compactMap { _ in library(now: now).surprise(collectionID: nil, kind: nil, using: &first)?.id }
        let picksB = (0..<5).compactMap { _ in library(now: now).surprise(collectionID: nil, kind: nil, using: &second)?.id }

        XCTAssertEqual(picksA.count, 5)
        XCTAssertEqual(picksA, picksB)
    }

    func testSurpriseRespectsScopeAndReturnsNilWhenEmpty() throws {
        let now = date(2026, 11, 29)
        let reading = BookmarkCollection(name: "Reading", sortPosition: 0)
        context.insert(reading)
        let filedSnippet = insert("filed-snippet", createdAt: now)
        filedSnippet.kind = .text
        filedSnippet.collection = reading
        let filedLink = insert("filed-link", createdAt: now)
        filedLink.collection = reading
        let deletedSnippet = insert("deleted-snippet", createdAt: now)
        deletedSnippet.kind = .text
        deletedSnippet.collection = reading
        deletedSnippet.deletedAt = now
        _ = insert("loose-link", createdAt: now)
        try context.save()

        var generator = SeededGenerator(state: 7)
        for _ in 0..<10 {
            let pick = library(now: now).surprise(collectionID: reading.id, kind: .text, using: &generator)
            XCTAssertEqual(pick?.id, filedSnippet.id)
        }
        XCTAssertNil(library(now: now).surprise(collectionID: nil, kind: .image, using: &generator))
        XCTAssertNil(library(now: now).surprise(collectionID: UUID(), kind: nil, using: &generator))
    }

    // MARK: - On This Day

    func testOnThisDayExcludesCurrentYear() throws {
        let now = date(2026, 11, 29, hour: 18)
        let lastYear = insert("2025", createdAt: date(2025, 11, 29, hour: 9))
        let twoYearsAgo = insert("2024", createdAt: date(2024, 11, 29, hour: 23))
        _ = insert("today", createdAt: date(2026, 11, 29, hour: 8))
        _ = insert("yesterday-last-year", createdAt: date(2025, 11, 28))
        let deleted = insert("deleted", createdAt: date(2023, 11, 29))
        deleted.deletedAt = now
        try context.save()

        let items = library(now: now).onThisDay(limit: 10)

        // Newest year first.
        XCTAssertEqual(items.map(\.id), [lastYear.id, twoYearsAgo.id])
        XCTAssertEqual(library(now: now).onThisDay(limit: 1).map(\.id), [lastYear.id])
    }

    func testOnThisDayIncludesLeapDayOnFeb28NonLeapYear() throws {
        let leapDay = insert("leap", createdAt: date(2024, 2, 29))
        let feb28 = insert("feb28", createdAt: date(2025, 2, 28))
        try context.save()

        let nonLeap = library(now: date(2026, 2, 28)).onThisDay(limit: 10)
        XCTAssertEqual(nonLeap.map(\.id), [feb28.id, leapDay.id])

        // In a leap year, Feb 29 items belong to Feb 29 only.
        let leapYearFeb28 = library(now: date(2028, 2, 28)).onThisDay(limit: 10)
        XCTAssertEqual(leapYearFeb28.map(\.id), [feb28.id])
        let leapYearFeb29 = library(now: date(2028, 2, 29)).onThisDay(limit: 10)
        XCTAssertEqual(leapYearFeb29.map(\.id), [leapDay.id])
    }

    func testOnThisDayEmpty() throws {
        let now = date(2026, 11, 29)
        XCTAssertTrue(library(now: now).onThisDay(limit: 5).isEmpty)
        XCTAssertTrue(library(now: now).forgotten(limit: 5).isEmpty)

        _ = insert("other-day", createdAt: date(2025, 6, 1))
        try context.save()

        XCTAssertTrue(library(now: now).onThisDay(limit: 5).isEmpty)
    }

    // MARK: - Fixtures

    @discardableResult
    private func insert(_ slug: String, createdAt: Date) -> Bookmark {
        let bookmark = Bookmark(
            urlString: "https://example.com/\(slug)",
            normalizedURLString: "https://example.com/\(slug)",
            createdAt: createdAt
        )
        bookmark.title = slug
        context.insert(bookmark)
        return bookmark
    }
}
