import XCTest
@testable import GrokMeter

@MainActor
final class SharedItemNotificationTests: XCTestCase {
    func testSharedThresholdsNeverComposeARefreshDelta() {
        let delta = LegacyUsageJumpSnapshot(mode: .percent, reference: 10, current: 90, limit: 100)
        XCTAssertNil(NotificationManager.legacyUsageContent(percentUsed: 90, level: .none,
            threshold: 80, mode: .sharedWeekly, jump: delta))
        let warning = NotificationManager.legacyUsageContent(percentUsed: 90, level: .warning,
            threshold: 80, mode: .sharedWeekly, jump: delta)
        XCTAssertEqual(warning?.body, "Your warning level is 80%.")
    }

    func testEachItemGetsAnIndependentBannerWithoutChangingThresholds() async {
        var identifiers = Set<String>()
        var bodies: [String] = []
        let manager = NotificationManager(requestAuthorization: { true }, deliver: {
            XCTAssertEqual($0.content.title, "High usage detected")
            XCTAssertTrue($0.content.userInfo.isEmpty)
            XCTAssertEqual(NotificationManager.clickAction(forNotificationIdentifier: $0.identifier, userInfo: $0.content.userInfo), .openPopover)
            XCTAssertTrue($0.identifier.hasPrefix("usage-jump-"))
            XCTAssertTrue(identifiers.insert($0.identifier).inserted)
            bodies.append($0.content.body)
        })
        manager.testHook_seed([80])
        manager.scheduleSharedItemJump(model: "grok-build", tokens: 210_000, estimatedPoints: 0.12) { true }
        manager.scheduleSharedItemJump(model: "Grok · grok-4.7", tokens: 175_000, estimatedPoints: 0.1) { true }
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(bodies, [
            "grok-build · 210K tokens\n≈0.12% of your weekly allowance",
            "Grok · grok-4.7 · 175K tokens\n≈0.10% of your weekly allowance"
        ])
        XCTAssertEqual(manager.notifiedThresholds, [80])
    }

    func testAbsentOrUnsafeLabelsAreOmitted() async {
        var bodies: [String] = []
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { bodies.append($0.content.body) })
        let labels: [String?] = [nil, "private@example.invalid", "grok\nInjected", "Account Holder"]
        for model in labels {
            manager.scheduleSharedItemJump(model: model, tokens: 1_200_000, estimatedPoints: 0.6859) { true }
        }
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(bodies, Array(repeating: "1.2M tokens\n≈0.69% of your weekly allowance", count: labels.count))
    }

    func testStaleItemsNeverAskForPermissionAndDenialDoesNotDeliver() async {
        var requests = 0
        let manager = NotificationManager(requestAuthorization: { requests += 1; return false },
                                          deliver: { _ in XCTFail("Unexpected delivery") })
        manager.scheduleSharedItemJump(model: nil, tokens: 210_000, estimatedPoints: 0.12) { false }
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(requests, 0)
        manager.scheduleSharedItemJump(model: nil, tokens: 210_000, estimatedPoints: 0.12) { true }
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(requests, 1)
    }

    func testResetBeforeWorkerStartsRetiresTheWholeBatch() async {
        let manager = NotificationManager(requestAuthorization: { XCTFail("Stale authorization"); return false },
                                          deliver: { _ in XCTFail("Unexpected delivery") })
        for _ in 0..<2 {
            manager.scheduleSharedItemJump(model: nil, tokens: 210_000, estimatedPoints: 0.12) { true }
        }
        manager.resetNotifications()
        await manager.waitUntilUsageIdle()
    }

    func testRechecksScopeAndRevisionAfterAuthorization() async {
        @MainActor final class Scope { var active = true }
        for reset in [false, true] {
            let scope = Scope()
            var permission: CheckedContinuation<Bool, Never>?
            let started = expectation(description: "Permission requested")
            let manager = NotificationManager(requestAuthorization: {
                guard permission == nil else { XCTFail("Stale authorization"); return false }
                return await withCheckedContinuation {
                    permission = $0
                    started.fulfill()
                }
            }, deliver: { _ in XCTFail("Stale notification") })
            let current = { @MainActor in scope.active }
            manager.scheduleSharedItemJump(model: nil, tokens: 210_000, estimatedPoints: 0.12, isCurrent: current)
            manager.scheduleSharedItemJump(model: nil, tokens: 220_000, estimatedPoints: 0.13, isCurrent: current)
            await fulfillment(of: [started], timeout: 1)
            if reset { manager.invalidatePendingUsageNotifications() }
            else { scope.active = false }
            permission?.resume(returning: true)
            await manager.waitUntilUsageIdle()
        }
    }
}
