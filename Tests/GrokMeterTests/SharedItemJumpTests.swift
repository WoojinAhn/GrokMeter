import XCTest
@testable import GrokMeter

final class SharedItemJumpTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_794_873_500)

    private func calibration(_ seconds: Double, percent: Double = 25, total: Int = 50_000_000) -> SharedAllowanceCalibration {
        let cycle = UsageCycle(start: start, end: start.addingTimeInterval(604_800))
        let time = start.addingTimeInterval(seconds)
        return SharedAllowanceCalibration(weekly: .init(percentUsed: percent, period: cycle), includedTokens: total,
                                          through: time, confirmedAt: time)!
    }

    private func item(_ id: String?, _ tokens: Int?, _ kind: RecentUsageKind = .included, at seconds: Double = 10) -> RecentUsageEntry {
        RecentUsageEntry(date: start.addingTimeInterval(seconds), model: nil, kind: kind, tokens: tokens,
                         chargedCents: nil, billingItemID: id)
    }

    func testUsesUnroundedSharesAndRejectsIneligibleRows() {
        var tracker = SharedItemJumpTracker()
        XCTAssertTrue(tracker.accept([], calibration: calibration(1)).isEmpty)
        let items = [item("below", 159_999), item("one", 160_000), item("almost", 199_999), item("two", 200_000),
                     item("grant", 400_000, .creditGrant), item("correction", 400_000, .adjustment),
                     item("paid", 400_000, .additionalUsage), item("free", 400_000, .free),
                     item("bad", 50_000_001), item("missing", nil), item(nil, 500_000), item("   ", 500_000),
                     item("old", 500_000, at: -10), item("future", 500_000, at: 11)]
        XCTAssertEqual(tracker.accept(items, calibration: calibration(10)).map(\.tier), [.one, .one, .two])
    }

    func testExactDecimalBoundariesDespiteBinaryRounding() {
        var tracker = SharedItemJumpTracker()
        _ = tracker.accept([], calibration: calibration(1))
        XCTAssertEqual(tracker.accept([item("a", 80)], calibration: calibration(10, percent: 0.172, total: 172)).first?.tier, .one)
        XCTAssertEqual(tracker.accept([item("b", 100)], calibration: calibration(11, percent: 0.102, total: 102)).first?.tier, .two)
    }

    func testSilentSeedLateArrivalReorderingAndRecalibration() {
        var tracker = SharedItemJumpTracker()
        let first = item("history", 200_000, at: 1)
        XCTAssertTrue(tracker.accept([first], calibration: calibration(2)).isEmpty)
        let small = item("small", 100_000)
        XCTAssertTrue(tracker.accept([small, first], calibration: calibration(12)).isEmpty)
        let delayed = item("late", 200_000, at: 6)
        let older = item("backfill", 200_000, at: 1)
        let changed = [item("history", 300_000), older, delayed, small]
        XCTAssertEqual(tracker.accept(changed, calibration: calibration(15, percent: 75)).map(\.tokens), [200_000])
        XCTAssertTrue(tracker.accept([], calibration: calibration(16)).isEmpty)
        XCTAssertTrue(tracker.accept(changed.reversed(), calibration: calibration(17)).isEmpty)
    }

    func testIncompleteNewRowsCanBeClassifiedOnceTokensAndTotalsAreAvailable() {
        var tracker = SharedItemJumpTracker()
        _ = tracker.accept([], calibration: calibration(1))
        let missing = [item("missing", nil), item("pending", 200_000)]
        XCTAssertTrue(tracker.accept(missing, calibration: calibration(11, total: 100_000)).isEmpty)
        let current = [item("missing", 200_000), item("pending", 200_000)]
        XCTAssertEqual(tracker.accept(current, calibration: calibration(12)).count, 2)
        XCTAssertTrue(tracker.accept(current, calibration: calibration(13)).isEmpty)
    }

    func testIdentitySurvivesSortingButIsNeverSerialized() throws {
        let json = #"{"data":[{"billingItemId":"private-id","eventTime":"2026-11-16T23:58:30Z","chargeCategory":"usage","usageType":"included","totalTokens":"300000"}],"pagination":{"hasMore":false}}"#
        let response = try JSONDecoder().decode(SharedBillingItemsResponse.self, from: Data(json.utf8))
        let snapshot = try response.candidate(start: start, end: start.addingTimeInterval(20))
        XCTAssertEqual(snapshot.entries.first?.billingItemID, "private-id")
        let encoded = try JSONEncoder().encode(snapshot)
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("private-id"))
        XCTAssertNil(try JSONDecoder().decode(RecentUsageCandidate.self, from: encoded).entries.first?.billingItemID)
    }
}
