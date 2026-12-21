import XCTest
@testable import GrokMeter

final class AllowanceHistoryTests: XCTestCase {
    private let hour: TimeInterval = 3_600
    private let week: TimeInterval = 7 * 86_400
    private let reset = Date(timeIntervalSince1970: 1_800_001_800)

    private func reading(_ offset: TimeInterval, used: Double, period: UsageCycle? = nil) -> AllowanceObservation {
        let start = reset.addingTimeInterval(floor(offset / week) * week)
        let cycle = period ?? UsageCycle(start: start, end: start.addingTimeInterval(week))!
        return .init(observedAt: reset.addingTimeInterval(offset), period: cycle, percentUsed: used)
    }

    func testRollingWindowBeginsEmptyAndIncludesNowWithoutFillingOtherIntervals() {
        var history = AllowanceHistory()
        let empty = history.buckets(at: reset)
        XCTAssertEqual(empty.count, 56)
        XCTAssertTrue(empty.allSatisfy { $0.observation == nil && $0.resetAt == nil })
        let full = reading(0, used: 0)
        history.record(full)
        let first = history.buckets(at: reset)
        XCTAssertEqual(first.compactMap(\.observation), [full])
        XCTAssertEqual(first.last?.observation, full)
        let zero = reading(36 * hour, used: 100)
        history.record(zero)
        let later = history.buckets(at: zero.observedAt)
        XCTAssertEqual(later.compactMap(\.observation), [full, zero])
        XCTAssertEqual(later[53].observation, full)
        XCTAssertNil(later[54].observation)
        XCTAssertEqual(later[55].observation, zero)
        XCTAssertEqual(history.buckets(at: reset), first)
    }

    func testConfirmedBoundarySplitsOneSlotAndKeepsBothObservationsInTheSameHour() {
        var history = AllowanceHistory()
        let before = reading(-60, used: 88)
        let after = reading(60, used: 4)
        history.record(before)
        history.record(after)

        let buckets = history.buckets(at: reset.addingTimeInterval(hour))
        XCTAssertEqual(buckets.count, 57)
        XCTAssertEqual(buckets.compactMap(\.resetAt), [reset])
        XCTAssertEqual(buckets[55].end, reset)
        XCTAssertEqual(buckets[55].observation, before)
        XCTAssertEqual(buckets[56].start, reset)
        XCTAssertEqual(buckets[56].observation, after)
    }

    func testOfflineAtResetMarksBoundaryWithoutManufacturingFullAllowance() throws {
        var history = AllowanceHistory()
        history.record(reading(-60, used: 100))
        let firstNew = reading(36 * hour, used: 13)
        history.record(firstNew)

        let buckets = history.buckets(at: firstNew.observedAt)
        XCTAssertEqual(buckets.count, 56)
        let boundary = try XCTUnwrap(buckets.first { $0.resetAt != nil })
        XCTAssertEqual(boundary.start, reset)
        XCTAssertNil(boundary.observation)
        XCTAssertEqual(buckets.compactMap(\.observation).last, firstNew)
        XCTAssertEqual(buckets.compactMap(\.observation).count, 2)
    }

    func testReadingAtExactResetBelongsToNewPeriodEvenAtRightEdge() {
        var history = AllowanceHistory()
        let lastOld = reading(-10, used: 92)
        history.record(lastOld)
        let firstNew = reading(0, used: 1)
        history.record(firstNew)
        let buckets = history.buckets(at: reset)
        XCTAssertEqual(buckets.compactMap(\.observation), [lastOld, firstNew])
        XCTAssertEqual(buckets.last?.start, reset)
        XCTAssertEqual(buckets.last?.end, reset)
        XCTAssertEqual(buckets.compactMap(\.resetAt), [reset])
        XCTAssertTrue(buckets.dropLast().allSatisfy { $0.start < $0.end })
    }

    func testEarlyNewPeriodKeepsBothReadingsWithoutConfirmingReset() {
        var history = AllowanceHistory()
        let oldPeriod = UsageCycle(start: reset.addingTimeInterval(-week + hour),
                                   end: reset.addingTimeInterval(hour))!
        let lastOld = reading(-10, used: 92, period: oldPeriod)
        let firstNew = reading(1, used: 1)
        history.record(lastOld)
        history.record(firstNew)
        let buckets = history.buckets(at: firstNew.observedAt)
        XCTAssertEqual(buckets.compactMap(\.observation), [lastOld, firstNew])
        XCTAssertEqual(buckets.last?.start, reset)
        XCTAssertTrue(buckets.compactMap(\.resetAt).isEmpty)
    }

    func testDelayedNewPeriodPreservesBothReadingsWithoutMarkingAnUnconfirmedReset() {
        var history = AllowanceHistory()
        let lastOld = reading(-10, used: 92)
        let delayed = UsageCycle(start: reset.addingTimeInterval(hour), end: reset.addingTimeInterval(week + hour))!
        let firstNew = reading(hour + 30, used: 3, period: delayed)
        history.record(lastOld)
        history.record(firstNew)
        let buckets = history.buckets(at: firstNew.observedAt)
        XCTAssertEqual(buckets.compactMap(\.observation), [lastOld, firstNew])
        XCTAssertTrue(buckets.compactMap(\.resetAt).isEmpty)
    }

    func testRevisedPeriodOverlappingEarlierReadingDoesNotSplitSlot() {
        var history = AllowanceHistory()
        history.record(reading(120, used: 60))
        let revised = UsageCycle(start: reset.addingTimeInterval(60), end: reset.addingTimeInterval(week + 60))!
        let latest = reading(240, used: 59, period: revised)
        history.record(latest)
        let buckets = history.buckets(at: latest.observedAt)
        XCTAssertEqual(buckets.count, 56)
        XCTAssertEqual(buckets.compactMap(\.observation), [latest])
        XCTAssertTrue(buckets.compactMap(\.resetAt).isEmpty)
    }

    func testCorrectionSkippedCycleAndRevisedCycleNeverInferResets() {
        var history = AllowanceHistory()
        history.record(reading(0, used: 55))
        history.record(reading(15 * hour, used: 23.145))
        let revised = UsageCycle(start: reset.addingTimeInterval(week - 1),
                                 end: reset.addingTimeInterval(2 * week - 1))!
        history.record(reading(week, used: 2, period: revised))
        let latest = reading(3 * week, used: 0)
        history.record(latest)
        let buckets = history.buckets(at: latest.observedAt)
        XCTAssertEqual(buckets.compactMap { $0.observation?.percentUsed }, [55, 23.145, 2, 0])
        XCTAssertTrue(buckets.compactMap(\.resetAt).isEmpty)
    }

    func testInvalidAndLateObservationsNeverReplaceLatestValidReading() {
        var history = AllowanceHistory()
        let latest = reading(120, used: 19.99)
        history.record(latest)
        history.record(reading(60, used: 42))
        history.record(reading(week, used: 7, period: latest.period))
        history.record(reading(360, used: 5, period: reading(week, used: 0).period))
        for bad in [Double.nan, .infinity, -.infinity, -0.001, 100.01] {
            history.record(reading(600, used: bad))
        }
        XCTAssertEqual(history.observations, [latest])
    }

    func testHourlyCompactionPreservesBothSidesOfMovingHalfDayBoundary() {
        var history = AllowanceHistory()
        let before = reading(hour - 1200, used: 25)
        let after = reading(hour + 1200, used: 27)
        for sample in [before, reading(hour + 1, used: 26), after] { history.record(sample) }
        let buckets = history.buckets(at: reset.addingTimeInterval(13 * hour))
        XCTAssertEqual(buckets.compactMap(\.observation), [before, after])
    }

    func testHourlyCompactionKeepsFirstAndLastAndTrimsAtExactly28Days() {
        var history = AllowanceHistory()
        let first = reading(0, used: 1)
        history.record(first)
        let newer = reading(1, used: 2)
        history.record(newer)
        history.record(newer)
        XCTAssertEqual(history.observations, [first, newer])

        let atCutoff = reading(4 * week + 1, used: 1)
        history.record(atCutoff)
        XCTAssertEqual(history.observations.first, newer)
        let latest = reading(4 * week + 2, used: 3)
        history.record(latest)
        XCTAssertEqual(history.observations, [atCutoff, latest])
    }

    func testElapsedTimeWindowsCoverDSTTransitionWithoutOverlapOrClockShift() {
        let now = Date(timeIntervalSince1970: 1_773_619_200)
        let buckets = AllowanceHistory().buckets(at: now)
        XCTAssertEqual(buckets.first?.start, now.addingTimeInterval(-4 * week))
        XCTAssertEqual(buckets.last?.end, now)
        XCTAssertTrue(buckets.allSatisfy { $0.end.timeIntervalSince($0.start) == 12 * hour })
        XCTAssertTrue(zip(buckets, buckets.dropFirst()).allSatisfy { $0.end == $1.start })
    }

    @MainActor
    func testStorageRetainsOnlyMatchingScopeAndClearsOnMismatchOrLogout() throws {
        let name = "AllowanceHistoryTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let scope = AllowanceHistoryScope(subjectDigest: "owner-a", tier: "plan-a")
        let store = AllowanceHistoryStore(defaults: defaults)
        var history = AllowanceHistory()
        history.record(reading(0, used: 1.5))
        store.save(history, scope: scope)
        let encoded = try XCTUnwrap(defaults.persistentDomain(forName: name)?.values.first as? Data)
        let text = String(decoding: encoded, as: UTF8.self)
        XCTAssertFalse(text.contains("owner-a"))
        XCTAssertFalse(text.contains("plan-a"))
        let relaunched = AllowanceHistoryStore(defaults: defaults)
        XCTAssertEqual(relaunched.load(scope: scope, now: reset), history)
        XCTAssertEqual(relaunched.load(scope: AllowanceHistoryScope(subjectDigest: "owner-a", tier: "plan-b"), now: reset), .init())
        XCTAssertEqual(store.load(scope: scope, now: reset), .init())
        store.save(history, scope: scope)
        store.clear()
        XCTAssertEqual(relaunched.load(scope: scope, now: reset), .init())
    }

    @MainActor
    func testSuccessfulRefreshDuringClockRollbackPreservesLaterObservations() throws {
        let name = "AllowanceHistoryTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = AllowanceHistoryStore(defaults: defaults)
        let scope = AllowanceHistoryScope(subjectDigest: "account", tier: "premium")
        let later = reading(3 * hour, used: 30)
        let earlier = reading(hour, used: 10)
        var saved = AllowanceHistory()
        saved.record(later)
        store.save(saved, scope: scope)
        var restored = store.load(scope: scope, now: earlier.observedAt)
        restored.record(earlier)
        XCTAssertEqual(restored.buckets(at: earlier.observedAt).compactMap(\.observation), [earlier])
        store.save(restored, scope: scope)
        let next = AllowanceHistoryStore(defaults: defaults)
        XCTAssertEqual(next.load(scope: scope, now: later.observedAt).observations, [earlier, later])
    }

    @MainActor
    func testLoadPrunesOldDataHidesFutureReadingsAndDiscardsCorruptStorage() throws {
        let name = "AllowanceHistoryTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let scope = AllowanceHistoryScope(subjectDigest: "account", tier: "plan")
        let store = AllowanceHistoryStore(defaults: defaults)
        var history = AllowanceHistory()
        let middle = reading(0, used: 2)
        history.record(reading(-week, used: 82))
        history.record(middle)
        store.save(history, scope: scope)
        let future = reset.addingTimeInterval(3 * week + 1)
        XCTAssertEqual(store.load(scope: scope, now: future).observations, [middle])
        XCTAssertEqual(store.load(scope: scope, now: reset).observations, [middle])
        XCTAssertTrue(store.load(scope: scope, now: reset.addingTimeInterval(-1)).observations.isEmpty)
        XCTAssertEqual(store.load(scope: scope, now: reset).observations, [middle])

        store.save(history, scope: scope)
        let key = try XCTUnwrap(defaults.persistentDomain(forName: name)?.keys.first)
        let invalidReading = try JSONSerialization.jsonObject(with: JSONEncoder().encode(reading(0, used: 300)))
        let binding = try JSONSerialization.jsonObject(with: JSONEncoder().encode(scope))
        let invalid = try JSONSerialization.data(withJSONObject: ["scope": binding, "observations": [invalidReading]])
        for payload in [Data("broken".utf8), Data(count: 300_000), invalid] {
            defaults.set(payload, forKey: key)
            XCTAssertEqual(store.load(scope: scope, now: reset), .init())
            XCTAssertNil(defaults.object(forKey: key))
        }
    }
}
