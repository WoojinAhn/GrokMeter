import XCTest
@testable import GrokMeter

@MainActor
final class SharedUsageRefreshTests: XCTestCase {
    nonisolated private static let cookie = "WorkosCursorSessionToken=shared-fixture"
    private var now = Date(timeIntervalSince1970: 1_794_873_500)

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    private func makeViewModel(provider: SharedUsageFixtureProvider, network: SharedRefreshNetwork = .init(),
                               capturedCookie: String? = SharedUsageRefreshTests.cookie,
                               notificationManager: NotificationManager? = nil,
                               activity: (any GrokSharedActivityFetching)? = nil) -> UsageViewModel {
        MockURLProtocol.requestHandler = { try network.respond($0) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let controller = SharedUsageController(provider: provider, now: { self.now })
        let suite = "SharedUsageRefreshTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let vm = makeTestUsageViewModel(apiClient: GrokAPIClient(configuration: configuration),
            refreshFeedback: RefreshFeedback(timing: .immediate), notificationManager: notificationManager,
            sharedUsage: controller,
            sharedActivity: SharedActivityController(provider: activity, now: { self.now }), defaults: defaults)
        vm.keychainLoadHandler = { nil }
        if let capturedCookie { vm.testHook_setCookieHeader(capturedCookie) }
        vm.notificationEnabled = false
        vm.authState = .loggedIn
        return vm
    }

    func testCurrentSharedActivityUsesIndependentFeedbackAndPreservesLegacyPreference() async {
        let provider = SharedUsageFixtureProvider()
        let activity = SharedActivityFixture()
        let vm = makeViewModel(provider: provider, activity: activity)
        var deleted = 0
        vm.keychainDeleteHandler = { deleted += 1 }
        vm.setWeeklyChartMetric(.usageUnits)
        await vm.refresh()
        XCTAssertEqual(vm.sharedActivity.recent.value?.entries.first?.model, "Grok · fixture-model")
        XCTAssertEqual(vm.displayedWeeklyData?.count, 7)
        XCTAssertEqual(vm.effectiveWeeklyChartMetric, .tokens)
        XCTAssertEqual(vm.weeklyChartMetric, .usageUnits)
        XCTAssertNil(vm.recentUsage.snapshot)
        XCTAssertNotNil(vm.sharedActivity.paidReset.value)
        let credit = vm.sharedUsage.snapshot?.credit.value?.remainingCents
        await activity.setFailures(recent: true, daily: false, reset: true)
        await vm.refresh()
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(deleted, 0)
        XCTAssertEqual(vm.sharedActivity.recent.availability, .stale)
        XCTAssertEqual(vm.sharedActivity.daily.availability, .current)
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, credit)
        await provider.setPlan(#"{"isMerged":false}"#)
        await vm.refresh()
        XCTAssertNil(vm.sharedActivity.recent.value)
        XCTAssertNil(vm.sharedActivity.daily.value)
        XCTAssertNil(vm.sharedActivity.paidReset.value)
        XCTAssertEqual(vm.effectiveWeeklyChartMetric, .usageUnits)
    }

    private func setWeekly(_ percent: Double, provider: SharedUsageFixtureProvider,
                           end: TimeInterval = 1_794_873_600) async {
        let formatter = ISO8601DateFormatter()
        let startText = formatter.string(from: Date(timeIntervalSince1970: end - 604_800))
        let endText = formatter.string(from: Date(timeIntervalSince1970: end))
        await provider.setPlan("{\"isMerged\":true,\"planInfo\":{\"includedUsagePeriod\":\"INCLUDED_USAGE_PERIOD_WEEKLY\",\"includedUsageResetsAt\":\"\(Int64(end * 1000))\"}}")
        await provider.setPeriod("{\"billingCycleStart\":\"\(startText)\",\"billingCycleEnd\":\"\(endText)\",\"planUsage\":{\"totalPercentUsed\":\(percent)}}")
    }

    private func itemFixture() -> AllowanceFixture {
        let end = Date(timeIntervalSince1970: 1_794_873_600)
        return AllowanceFixture(weekly: SharedWeeklyUsage(percentUsed: 25,
            period: UsageCycle(start: end.addingTimeInterval(-604_800), end: end)))
    }

    func testIndependentBillingItemsWithUnchangedWeeklyPercent() async {
        let activity = itemFixture()
        let provider = SharedUsageFixtureProvider()
        var messages: [String] = []
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { messages.append($0.content.body) })
        let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
        vm.setJumpIntensity(.bold)
        await activity.setItems(["history": 400_000])
        await vm.refresh()
        XCTAssertNotNil(vm.sharedActivity.allowance)
        XCTAssertNil(vm.lastJump)
        now.addTimeInterval(5)
        await activity.setItems(["small-a": 120_000, "small-b": 120_000])
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        now.addTimeInterval(5)
        await activity.setItems(["medium": 160_000])
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .one)
        now.addTimeInterval(5)
        await activity.setItems(["large-a": 200_000, "large-b": 240_000, "medium": 160_000, "last": 190_000])
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
        XCTAssertEqual(vm.lastJump?.deltaPct, 0.12)
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(messages.count, 2)
        now.addTimeInterval(5)
        await setWeekly(85, provider: provider)
        await vm.refresh()
        await manager.waitUntilUsageIdle()
        XCTAssertNil(vm.lastJump)
        XCTAssertEqual(messages.count, 2)
    }

    func testSharedThresholdCrossingsDeduplicateWithinWeeklyPeriod() async {
        let provider = SharedUsageFixtureProvider()
        var messages: [UsageNotificationContent] = []
        let manager = NotificationManager(requestAuthorization: { true }, deliver: {
            messages.append(.init(title: $0.content.title, body: $0.content.body))
        })
        let vm = makeViewModel(provider: provider, notificationManager: manager)
        vm.setNotificationEnabled(true)
        vm.setWarningThreshold(80)
        vm.setCriticalThreshold(90)
        for percent in [79.0, 85, 85, 95, 95] {
            await setWeekly(percent, provider: provider)
            await vm.refresh()
        }
        XCTAssertEqual(messages.map(\.title), ["Weekly included usage 85.0% · Warning", "Weekly included usage 95.0% · Critical"])
        XCTAssertEqual(manager.notifiedThresholds, [80, 90])
        XCTAssertTrue(messages.allSatisfy { !$0.body.contains("$") && !$0.body.contains("monthly") })
    }

    func testFreshWeeklyAlertsAndJumpSurviveCreditAndCapFailures() async {
        let provider = SharedUsageFixtureProvider()
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
        let activity = itemFixture()
        let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
        vm.setNotificationEnabled(true)
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.setItems(["high": 200_000])
        await setWeekly(85, provider: provider)
        await provider.setFailures(prepaid: .transport, cap: .forbidden)
        await vm.refresh()
        XCTAssertEqual(deliveries, 1)
        XCTAssertEqual(vm.lastJump?.mode, .percent)
        XCTAssertEqual(vm.lastJump?.deltaCanonical, 0.34)
        XCTAssertEqual(vm.lastJump?.tier, .two)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.availability, .current)
        XCTAssertTrue(vm.isDataStale)
    }

    func testWeeklyDeltaCorrectionsAndTopUpsNeverCreateItemJumps() async {
        let provider = SharedUsageFixtureProvider()
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        await setWeekly(40, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        await setWeekly(20, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        await provider.setPrepaid(#"{"billingMode":"PREPAID_BILLING_MODE_PREPAID","eligible":true,"availableCents":8200,"spentThisMonthCents":700}"#)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        await setWeekly(25, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
    }

    func testSharedBoldPreservesJumpToggleAndIntensitySemantics() async {
        for intensity in JumpIntensity.allCases {
            for enabled in [false, true] {
                let provider = SharedUsageFixtureProvider()
                var messages: [UsageNotificationContent] = []
                let manager = NotificationManager(requestAuthorization: { true }, deliver: {
                    messages.append(.init(title: $0.content.title, body: $0.content.body))
                })
                let activity = itemFixture()
                let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
                vm.setJumpIntensity(intensity)
                vm.setJumpEffectEnabled(enabled)
                vm.setJumpGlyphStyle(.dollar)
                await vm.refresh()
                now.addTimeInterval(5)
                await activity.setItems(["high": 200_000])
                await vm.refresh()
                await manager.waitUntilUsageIdle()
                XCTAssertEqual(vm.lastJump?.tier, enabled ? .two : nil)
                XCTAssertEqual(vm.jumpGlyphStyle, .dollar)
                XCTAssertEqual(messages.count, enabled && intensity == .bold ? 1 : 0)
                if let message = messages.first {
                    XCTAssertEqual(message.title, "High usage detected")
                    XCTAssertEqual(message.body, "grok-build · 200K tokens\n≈0.10% of your weekly allowance")
                }
            }
        }
    }

    func testFailedWeeklyReadingRetainsDedupButReseedsJumpOnRecovery() async {
        let provider = SharedUsageFixtureProvider()
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
        let activity = itemFixture()
        let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
        vm.setNotificationEnabled(true)
        await setWeekly(85, provider: provider)
        await vm.refresh()
        await provider.setFailures(period: .transport)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        XCTAssertEqual(deliveries, 1)
        XCTAssertEqual(manager.notifiedThresholds, [80])
        await provider.setFailures()
        now.addTimeInterval(5)
        await activity.setItems(["recovery": 200_000])
        await setWeekly(89, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        XCTAssertEqual(deliveries, 1)
        now.addTimeInterval(5)
        await activity.setItems(["fresh": 200_000])
        await setWeekly(95, provider: provider)
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
        XCTAssertEqual(deliveries, 2)
    }

    func testPrimaryFailureReseedsSharedJumpBaseline() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        let activity = itemFixture()
        let vm = makeViewModel(provider: provider, network: network, activity: activity)
        await vm.refresh()
        network.configure(profileStatus: 503)
        await vm.refresh()
        network.configure(profileStatus: 200)
        now.addTimeInterval(5)
        await activity.setItems(["recovery": 200_000])
        await setWeekly(60, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        now.addTimeInterval(5)
        await activity.setItems(["fresh": 200_000])
        await setWeekly(65, provider: provider)
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
    }

    func testMissingAndExpiredWeeklyReadingsCannotAlertOrSeedJump() async {
        for expired in [false, true] {
            let provider = SharedUsageFixtureProvider()
            var deliveries = 0
            let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
            let vm = makeViewModel(provider: provider, notificationManager: manager)
            vm.setNotificationEnabled(true)
            if expired { now = Date(timeIntervalSince1970: 1_794_873_601) }
            else { await provider.setFailures(period: .transport) }
            await setWeekly(85, provider: provider)
            await vm.refresh()
            XCTAssertEqual(deliveries, 0)
            XCTAssertNil(vm.lastJump)
            now = Date(timeIntervalSince1970: 1_794_873_500)
            await provider.setFailures()
            await setWeekly(89, provider: provider)
            await vm.refresh()
            XCTAssertEqual(deliveries, 1)
            XCTAssertNil(vm.lastJump)
        }
    }

    func testWeeklyRolloverRearmsThresholdWithoutSyntheticJump() async {
        let provider = SharedUsageFixtureProvider()
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
        let vm = makeViewModel(provider: provider, notificationManager: manager)
        vm.setNotificationEnabled(true)
        await setWeekly(85, provider: provider)
        await vm.refresh()
        now = now.addingTimeInterval(604_800)
        await setWeekly(89, provider: provider, end: 1_795_478_400)
        await vm.refresh()
        XCTAssertEqual(deliveries, 2)
        XCTAssertNil(vm.lastJump)
        await vm.refresh()
        XCTAssertEqual(deliveries, 2)
    }

    func testAccountAndCredentialChangesRearmWithoutCrossOwnerJump() async {
        for changesAccount in [false, true] {
            let provider = SharedUsageFixtureProvider()
            let network = SharedRefreshNetwork()
            var deliveries = 0
            let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
            let vm = makeViewModel(provider: provider, network: network, notificationManager: manager)
            vm.setNotificationEnabled(true)
            await setWeekly(85, provider: provider)
            await vm.refresh()
            if changesAccount { network.configure(subject: "new-owner") }
            else { vm.testHook_setCookieHeader("WorkosCursorSessionToken=replaced") }
            await setWeekly(89, provider: provider)
            await vm.refresh()
            XCTAssertEqual(deliveries, 2)
            XCTAssertNil(vm.lastJump)
            await vm.refresh()
            XCTAssertEqual(deliveries, 2)
        }
    }

    func testLegacySharedTransitionsDoNotReuseAlertOrJumpState() async {
        let provider = SharedUsageFixtureProvider()
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in deliveries += 1 })
        let vm = makeViewModel(provider: provider, notificationManager: manager)
        vm.setNotificationEnabled(true)
        await setWeekly(85, provider: provider)
        await vm.refresh()
        await provider.setPlan(#"{"isMerged":false}"#)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        XCTAssertTrue(manager.notifiedThresholds.isEmpty)
        XCTAssertNil(vm.lastJump)
        await setWeekly(89, provider: provider)
        await vm.refresh()
        XCTAssertEqual(deliveries, 2)
        XCTAssertNil(vm.lastJump)
    }

    func testSharedItemContinuityAfterSleepDisablingAndCalibrationFailure() async {
        let activity = itemFixture()
        let provider = SharedUsageFixtureProvider()
        let vm = makeViewModel(provider: provider, activity: activity)
        await vm.refresh()
        for reason in ["sleep", "disabled", "unconfirmed"] {
            switch reason {
            case "sleep":
                vm.systemWillSleep()
                vm.systemDidWake()
            case "disabled":
                vm.setJumpEffectEnabled(false)
                vm.setJumpEffectEnabled(true)
            default:
                await provider.setFailures(period: .transport)
                await vm.refresh()
                await provider.setFailures()
            }
            now.addTimeInterval(5)
            await activity.setItems([reason: 200_000])
            await vm.refresh()
            XCTAssertNil(vm.lastJump, reason)
            now.addTimeInterval(5)
            await activity.setItems(["new-" + reason: 200_000])
            await vm.refresh()
            XCTAssertEqual(vm.lastJump?.tier, .two, reason)
        }
        await activity.setAggregateFailure()
        now.addTimeInterval(5)
        await activity.setItems(["unverified": 200_000])
        await vm.refresh()
        XCTAssertNil(vm.sharedActivity.allowance)
        XCTAssertNil(vm.lastJump)
    }

    func testInFlightCalibrationCannotRestorePreSleepBaseline() async {
        let activity = itemFixture()
        let vm = makeViewModel(provider: SharedUsageFixtureProvider(), activity: activity)
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.holdAggregate()
        let pending = Task { await vm.refresh() }
        await activity.waitForAggregate()
        vm.systemWillSleep()
        now.addTimeInterval(15)
        vm.systemDidWake()
        await activity.releaseAggregate()
        await pending.value
        await activity.setItems(["sleep": 210_000])
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        now.addTimeInterval(5)
        await activity.setItems(["awake": 210_000])
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
    }

    func testFirstCalibratedItemAfterZeroUsageIsNotLost() async {
        let provider = SharedUsageFixtureProvider()
        let activity = itemFixture()
        let vm = makeViewModel(provider: provider, activity: activity)
        await setWeekly(0, provider: provider)
        await activity.setItems([:])
        await vm.refresh()
        XCTAssertNil(vm.sharedActivity.allowance)
        now.addTimeInterval(5)
        await activity.setItems(["first": 50_000_000])
        await setWeekly(0.1, provider: provider)
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
    }

    func testMissingCredentialReseedsEvenWhenSameIDEReappears() async {
        let activity = itemFixture()
        let provider = SharedUsageFixtureProvider()
        await setWeekly(85, provider: provider)
        var warnings = 0
        let manager = NotificationManager(requestAuthorization: { true }, deliver: { _ in warnings += 1 })
        let vm = makeViewModel(provider: provider, capturedCookie: nil, notificationManager: manager, activity: activity)
        vm.setNotificationEnabled(true)
        let ide: @Sendable () -> IDECredential? = {
            IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture)
        }
        vm.ideCredentialProvider = ide
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.setItems(["old": 200_000])
        await vm.refresh()
        XCTAssertEqual(vm.lastJump?.tier, .two)
        vm.ideCredentialProvider = { nil }
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        vm.ideCredentialProvider = ide
        now.addTimeInterval(5)
        await activity.setItems(["return": 200_000])
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        XCTAssertEqual(warnings, 1)
    }

    func testUnconfirmedEstimateDoesNotRetireAlreadyConfirmedNotification() async {
        let activity = itemFixture()
        let requested = expectation(description: "Item permission pending")
        var permission: CheckedContinuation<Bool, Never>?
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: {
            await withCheckedContinuation { permission = $0; requested.fulfill() }
        }, deliver: { _ in deliveries += 1 })
        let vm = makeViewModel(provider: SharedUsageFixtureProvider(), notificationManager: manager, activity: activity)
        vm.setJumpIntensity(.bold)
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.setItems(["confirmed": 210_000])
        await vm.refresh()
        await fulfillment(of: [requested], timeout: 1)
        await activity.setAggregateFailure()
        now.addTimeInterval(5)
        await activity.setItems(["unconfirmed": 220_000])
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        permission?.resume(returning: true)
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(deliveries, 1)
    }

    func testVisualItemDoesNotWaitForWeeklyThresholdPermission() async {
        let provider = SharedUsageFixtureProvider()
        let activity = itemFixture()
        let requested = expectation(description: "Threshold permission pending")
        var permission: CheckedContinuation<Bool, Never>?
        let manager = NotificationManager(requestAuthorization: {
            await withCheckedContinuation { permission = $0; requested.fulfill() }
        }, deliver: { _ in XCTFail("No permission") })
        let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
        vm.setNotificationEnabled(true)
        vm.setJumpIntensity(.normal)
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.setItems(["new": 210_000])
        await setWeekly(85, provider: provider)
        let pending = Task { await vm.refresh() }
        await fulfillment(of: [requested], timeout: 2)
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while vm.lastJump == nil && ContinuousClock.now < deadline { await Task.yield() }
        XCTAssertEqual(vm.lastJump?.tier, .two)
        permission?.resume(returning: false)
        await pending.value
    }

    func testWeeklyFailureRetiresPendingBoldEvenIfFreshnessRecoversBeforePermission() async {
        let provider = SharedUsageFixtureProvider()
        let requested = expectation(description: "Shared Bold requests permission")
        var permission: CheckedContinuation<Bool, Never>?
        var deliveries = 0
        let manager = NotificationManager(requestAuthorization: {
            await withCheckedContinuation { permission = $0; requested.fulfill() }
        }, deliver: { _ in deliveries += 1 })
        let activity = itemFixture()
        let vm = makeViewModel(provider: provider, notificationManager: manager, activity: activity)
        vm.setJumpIntensity(.bold)
        await vm.refresh()
        now.addTimeInterval(5)
        await activity.setItems(["pending": 200_000])
        await vm.refresh()
        await fulfillment(of: [requested], timeout: 1)
        await provider.setFailures(period: .transport)
        await vm.refresh()
        await provider.setFailures()
        await setWeekly(60, provider: provider)
        await vm.refresh()
        XCTAssertNil(vm.lastJump)
        permission?.resume(returning: true)
        await manager.waitUntilUsageIdle()
        XCTAssertEqual(deliveries, 0)
    }

    func testSharedPermissionWaitCannotDeliverExpiredOrRetiredObservation() async {
        for invalidation in ["expired", "logout", "reconnect"] {
            let provider = SharedUsageFixtureProvider()
            let requested = expectation(description: "Shared threshold requests permission")
            var permission: CheckedContinuation<Bool, Never>?
            var deliveries = 0
            let manager = NotificationManager(requestAuthorization: {
                await withCheckedContinuation { permission = $0; requested.fulfill() }
            }, deliver: { _ in deliveries += 1 })
            let vm = makeViewModel(provider: provider, notificationManager: manager)
            vm.setNotificationEnabled(true)
            await setWeekly(85, provider: provider)
            let pending = Task { await vm.refresh() }
            await fulfillment(of: [requested], timeout: 1)
            switch invalidation {
            case "expired": now = Date(timeIntervalSince1970: 1_794_873_601)
            case "logout": vm.logout()
            default:
                vm.keychainSaveHandler = { _ in }
                vm.onLoginSuccess(cookieHeader: "WorkosCursorSessionToken=reconnected")
                vm.stopAutoRefreshForTests()
                vm.setNotificationEnabled(false)
            }
            permission?.resume(returning: true)
            await pending.value
            XCTAssertEqual(deliveries, 0, invalidation)
            XCTAssertTrue(manager.notifiedThresholds.isEmpty, invalidation)
            vm.stopAutoRefreshForTests()
            now = Date(timeIntervalSince1970: 1_794_873_500)
        }
    }

    func testSharedPlanPublishesIndependentSnapshotWithoutLegacyCollection() async {
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: SharedUsageFixtureProvider(), network: network)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertNil(vm.usageData)
        XCTAssertNil(vm.splitUsage.snapshot)
        XCTAssertNil(vm.recentUsage.snapshot)
        XCTAssertNil(vm.weeklyData)
        XCTAssertNil(vm.lastJump)
        XCTAssertEqual(vm.authenticatedUserInfo?.sub, "shared-subject")
        XCTAssertEqual(network.requests.map { $0.url!.path }.sorted(), ["/api/auth/me", "/api/usage", "/api/usage-summary"])
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.activeAuthSource, .browserLogin)
        XCTAssertEqual(vm.consecutiveFailureCount, 0)
    }

    func testCurrentPersonalTiersFetchSharedWeeklyAndPrepaidReadings() async {
        for membership in ["plus", "premium", "super", "unified_ultra"] {
            let provider = SharedUsageFixtureProvider()
            let network = SharedRefreshNetwork(membership: membership)
            let vm = makeViewModel(provider: provider, network: network)
            await vm.refresh()
            XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly, membership)
            XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25, membership)
            XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 6200, membership)
            XCTAssertEqual(vm.sharedUsage.snapshot?.monthlyUsed.value, 700, membership)
            XCTAssertEqual(vm.sharedUsage.snapshot?.paidCap.value, .limited(2500), membership)
            XCTAssertNil(vm.usageData, membership)
            XCTAssertEqual(vm.authState, .loggedIn, membership)
            let calls = await provider.calls
            XCTAssertEqual(calls.sorted(), ["cap", "period", "plan", "prepaid"], membership)
        }
    }

    func testPremiumResponseShapePublishesPurchasedCreditUsingExistingIDEAuth() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"""
            {"isMerged":true,"planInfo":{"planName":"Premium","price":"",
            "billingCycleEnd":"1797465600000","includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY",
            "includedUsageResetsAt":"1794873600000"},"nextUpgrade":{"tier":"super","name":"Super",
            "includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY"}}
            """#)
        await provider.setPrepaid(#"""
            {"billingMode":"PREPAID_BILLING_MODE_PREPAID","eligible":true,
            "availableCents":"2000","fundedCents":"2000","spentThisMonthCents":"0",
            "hasPaymentMethod":true,"topUps":[{"ticket":"1","origin":"TOPUP_MANUAL",
            "amountCents":"2000","status":"SUCCEEDED","createdAtMs":"1794800000000"}]}
            """#)
        let network = SharedRefreshNetwork(membership: "premium")
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 2000)
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.totalPurchasedCents, 2000)
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.percentUsed, 0)
        XCTAssertEqual(vm.sharedUsage.snapshot?.monthlyUsed.value, 0)
        XCTAssertEqual(vm.sharedUsage.snapshot?.autoTopUp.value?.enabled, false)
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.activeAuthSource, .ide)
        XCTAssertTrue(network.requests.allSatisfy { $0.value(forHTTPHeaderField: "Cookie") == "WorkosCursorSessionToken=ide-fixture" })
        let calls = await provider.calls
        XCTAssertEqual(calls.sorted(), ["cap", "period", "plan", "prepaid"])
    }

    func testCurrentPersonalTierRecoversFromUnsupportedWithoutRelogin() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork(membership: "future-scope")
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unsupported)
        network.configure(membership: "premium")
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 6200)
        XCTAssertEqual(vm.authState, .loggedIn)
        let calls = await provider.calls
        XCTAssertEqual(calls.sorted(), ["cap", "period", "plan", "plan", "prepaid"])
    }

    func testSharedRPC401KeepsAcceptedIDEAuthAndDoesNotFallback() async {
        let network = SharedRefreshNetwork()
        let provider = SharedUsageFixtureProvider()
        await provider.setFailures(prepaid: .unauthorized, cap: .forbidden)
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        var deletions = 0
        var expiries = 0
        vm.keychainDeleteHandler = { deletions += 1 }
        vm.sessionExpiredNotifier = { expiries += 1 }
        await vm.refresh()
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.activeAuthSource, .ide)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertEqual(vm.consecutiveFailureCount, 1)
        XCTAssertNotNil(vm.errorMessage)
        XCTAssertEqual(deletions, 0)
        XCTAssertEqual(expiries, 0)
        XCTAssertTrue(network.requests.allSatisfy { $0.value(forHTTPHeaderField: "Cookie") == "WorkosCursorSessionToken=ide-fixture" })
    }

    func testColdDetectorFailureSuppressesMonthlyDataWithoutExpiringAuth() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setFailures(plan: .invalidResponse)
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unavailable)
        XCTAssertNil(vm.usageData)
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.consecutiveFailureCount, 1)
    }

    func testKnownSharedDetectionFailureKeepsStaleValues() async {
        let provider = SharedUsageFixtureProvider()
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        let success = vm.lastSuccessAt
        await provider.setFailures(plan: .unauthorized)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertTrue(vm.isDataStale)
        XCTAssertEqual(vm.lastSuccessAt, success)
        XCTAssertEqual(vm.consecutiveFailureCount, 1)
        XCTAssertNil(vm.usageData)
        XCTAssertEqual(vm.authState, .loggedIn)
    }

    func testVerifiedLegacyRestoresExistingRefreshAfterSharedMode() async {
        let provider = SharedUsageFixtureProvider()
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        await provider.setPlan(#"{"isMerged":false}"#)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertEqual(vm.usageData?.planUsedCents, 8)
        XCTAssertNotNil(vm.recentUsage.snapshot)
    }

    func testTransitionFromLegacyRetiresPriorCollectorsAndJumpState() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        XCTAssertNotNil(vm.recentUsage.snapshot)
        let count = network.requests.count
        await provider.setPlan(#"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY","includedUsageResetsAt":"1794873600000"}}"#)
        await vm.refresh()
        XCTAssertEqual(network.requests.count - count, 3)
        XCTAssertNil(vm.usageData)
        XCTAssertNil(vm.recentUsage.snapshot)
        XCTAssertNil(vm.weeklyData)
        XCTAssertNil(vm.cachedWeeklyMode)
        XCTAssertNil(vm.lastJump)
    }

    func testKnownLegacyDetectionFailureKeepsVerifiedLegacyPath() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        await provider.setFailures(plan: .transport)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        XCTAssertEqual(vm.usageData?.planUsedCents, 8)
        XCTAssertEqual(vm.consecutiveFailureCount, 0)
    }

    func testKnownLegacyOwnerSurvivesSummaryAndDetectorFailureTogether() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        network.configure(summaryStatus: 503)
        await provider.setFailures(plan: .transport)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        XCTAssertNotNil(vm.usageData)
        XCTAssertEqual(vm.authState, .loggedIn)
    }

    func testColdExplicitNonpersonalScopeNeverFetchesPersonalWallet() async {
        for membership in ["business", "future-scope"] {
            for detectorFails in [false, true] {
                let provider = SharedUsageFixtureProvider()
                if detectorFails { await provider.setFailures(plan: .transport) }
                let network = SharedRefreshNetwork(membership: membership)
                let vm = makeViewModel(provider: provider, network: network)
                await vm.refresh()
                XCTAssertEqual(vm.sharedUsage.mode, detectorFails ? .unavailable : .unsupported, membership)
                XCTAssertNil(vm.sharedUsage.snapshot)
                XCTAssertNil(vm.usageData)
                let calls = await provider.calls
                XCTAssertEqual(calls, ["plan"])
            }
        }
    }

    func testMissingScopeKeepsSameOwnerSharedSnapshotStaleWithoutWalletFetch() async {
        for summaryStatus in [200, 503] {
            let provider = SharedUsageFixtureProvider()
            let network = SharedRefreshNetwork()
            let vm = makeViewModel(provider: provider, network: network)
            await vm.refresh()
            let previousCalls = await provider.calls.count
            network.configure(summaryStatus: summaryStatus, omitsMembership: true)
            await vm.refresh()
            XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
            XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 6200)
            XCTAssertTrue(vm.sharedUsage.isStale)
            XCTAssertEqual(vm.authenticatedUserInfo?.sub, "shared-subject")
            let calls = await provider.calls.count
            XCTAssertEqual(calls - previousCalls, 1)
        }
    }

    func testKnownLegacyNonpersonalScopeKeepsLegacyWhenDetectorFails() async {
        for membership in ["business", "future-scope"] {
            let provider = SharedUsageFixtureProvider()
            await provider.setPlan(#"{"isMerged":false}"#)
            let network = SharedRefreshNetwork(membership: membership)
            let vm = makeViewModel(provider: provider, network: network)
            await vm.refresh()
            XCTAssertEqual(vm.sharedUsage.mode, .legacy)
            await provider.setFailures(plan: .transport)
            await vm.refresh()
            XCTAssertEqual(vm.sharedUsage.mode, .legacy)
            XCTAssertNotNil(vm.usageData)
            XCTAssertNil(vm.sharedUsage.snapshot)
        }
    }

    func testPrimaryProfileFailureMarksSameOwnerSharedDataStale() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        let success = vm.lastSuccessAt
        network.configure(profileStatus: 503)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
        XCTAssertTrue(vm.isDataStale)
        XCTAssertEqual(vm.lastSuccessAt, success)
        XCTAssertEqual(vm.authState, .loggedIn)
    }

    func testExplicitUnsupportedPlanRetiresSharedSnapshotWhenSummaryFails() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        let previousCalls = await provider.calls.count
        network.configure(summaryStatus: 503)
        await provider.setPlan(#"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_MONTHLY"}}"#)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unsupported)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.lastSuccessAt)
        XCTAssertNil(vm.usageData)
        let calls = await provider.calls.count
        XCTAssertEqual(calls - previousCalls, 1)
    }

    func testKnownLegacyIDEProfile404AndDetectorFailurePreserveLegacyOwner() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        let previousCalls = await provider.calls.count
        network.configure(profileStatus: 404)
        await provider.setFailures(plan: .transport)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .legacy)
        XCTAssertEqual(vm.usageData?.planUsedCents, 8)
        XCTAssertEqual(vm.authenticatedUserInfo?.sub, "shared-subject")
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.activeAuthSource, .ide)
        XCTAssertEqual(vm.consecutiveFailureCount, 0)
        let calls = await provider.calls.count
        XCTAssertEqual(calls - previousCalls, 1)
    }

    func testLegacyToSharedWithIDEProfile404CannotFetchWalletOrPublishMonthlyUsage() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        let previousCalls = await provider.calls.count
        network.configure(profileStatus: 404)
        await provider.setPlan(#"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY","includedUsageResetsAt":"1794873600000"}}"#)
        await vm.refresh()
        XCTAssertTrue(vm.sharedUsage.suppressesLegacyMeter)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.usageData)
        XCTAssertEqual(vm.authenticatedUserInfo?.sub, "shared-subject")
        XCTAssertEqual(vm.authState, .loggedIn)
        XCTAssertEqual(vm.activeAuthSource, .ide)
        let calls = await provider.calls.count
        XCTAssertEqual(calls - previousCalls, 1)
    }

    func testSameIDEProfile404And503PreserveVerifiedSharedSnapshotWithoutWalletFetch() async {
        for status in [404, 503] {
            let provider = SharedUsageFixtureProvider()
            let network = SharedRefreshNetwork()
            let vm = makeViewModel(provider: provider, network: network)
            vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
            await vm.refresh()
            let lastSuccess = vm.lastSuccessAt
            let previousCalls = await provider.calls.count
            network.configure(profileStatus: status)
            await vm.refresh()
            XCTAssertEqual(vm.sharedUsage.mode, .sharedWeekly)
            XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 6200)
            XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.value?.percentUsed, 25)
            XCTAssertTrue(vm.sharedUsage.isStale)
            XCTAssertEqual(vm.lastSuccessAt, lastSuccess)
            XCTAssertEqual(vm.authenticatedUserInfo?.sub, "shared-subject")
            XCTAssertEqual(vm.authState, .loggedIn)
            XCTAssertEqual(vm.activeAuthSource, .ide)
            let calls = await provider.calls.count
            XCTAssertEqual(calls - previousCalls, 1)
            XCTAssertTrue(network.requests.allSatisfy { $0.value(forHTTPHeaderField: "Cookie") == "WorkosCursorSessionToken=ide-fixture" })
        }
    }

    func testColdIDEProfile404CannotEstablishSharedIdentity() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        network.configure(profileStatus: 404)
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unavailable)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.authenticatedUserInfo)
        let calls = await provider.calls
        XCTAssertEqual(calls, ["plan"])
    }

    func testChangedIDECredentialProfile404CannotReusePreviousSharedOwner() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        let previousCalls = await provider.calls.count
        network.configure(profileStatus: 404)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=changed-ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unavailable)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.authenticatedUserInfo)
        let calls = await provider.calls.count
        XCTAssertEqual(calls - previousCalls, 1)
    }

    func testAccountSwitchCannotKeepPreviousWalletWhenDetectionFails() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        network.configure(subject: "different-subject")
        await provider.setFailures(plan: .transport)
        await vm.refresh()
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertEqual(vm.sharedUsage.mode, .unavailable)
        XCTAssertEqual(vm.authenticatedUserInfo?.sub, "different-subject")
    }

    func testLogoutDiscardsLateSharedSuccessAndErrors() async {
        for error in [nil, .transport, .unauthorized] as [GrokSharedAPIError?] {
            let provider = SharedUsageFixtureProvider()
            let started = expectation(description: "Shared period request suspended")
            await provider.holdNextPeriod { started.fulfill() }
            let vm = makeViewModel(provider: provider)
            let refresh = Task { await vm.refresh() }
            await fulfillment(of: [started], timeout: 2)
            vm.logout()
            await provider.finishHeldPeriod(error: error)
            await refresh.value
            XCTAssertEqual(vm.authState, .loggedOut)
            XCTAssertNil(vm.sharedUsage.snapshot)
            XCTAssertNil(vm.authenticatedUserInfo)
            XCTAssertNil(vm.errorMessage)
            XCTAssertEqual(vm.consecutiveFailureCount, 0)
        }
    }

    func testReloginDiscardsOldOwnerResponseWithoutClobberingNewSuccess() async {
        for error in [nil, .transport, .unauthorized] as [GrokSharedAPIError?] {
            let provider = SharedUsageFixtureProvider()
            let started = expectation(description: "Old owner's shared period suspended")
            await provider.holdNextPeriod { started.fulfill() }
            let network = SharedRefreshNetwork()
            let vm = makeViewModel(provider: provider, network: network)
            let old = Task { await vm.refresh() }
            await fulfillment(of: [started], timeout: 2)
            vm.logout()
            network.configure(subject: "reconnected-subject")
            vm.keychainSaveHandler = { _ in }
            vm.onLoginSuccess(cookieHeader: "WorkosCursorSessionToken=reconnected")
            await vm.refresh()
            vm.stopAutoRefreshForTests()
            let success = vm.lastSuccessAt
            await provider.finishHeldPeriod(error: error)
            await old.value
            XCTAssertEqual(vm.authState, .loggedIn)
            XCTAssertEqual(vm.authenticatedUserInfo?.sub, "reconnected-subject")
            XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.availability, .current)
            XCTAssertEqual(vm.lastSuccessAt, success)
            XCTAssertEqual(vm.consecutiveFailureCount, 0)
            XCTAssertNil(vm.errorMessage)
        }
    }

    func testRejectedIDEWithoutBrowserCredentialClearsSharedOwner() async {
        let network = SharedRefreshNetwork()
        let vm = makeViewModel(provider: SharedUsageFixtureProvider(), network: network, capturedCookie: nil)
        vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.snapshot?.credit.value?.remainingCents, 6200)
        network.configure(profileStatus: 401)
        await vm.refresh()
        XCTAssertEqual(vm.authState, .loginRequired)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.authenticatedUserInfo)
    }

    func testPartialSharedRefreshCannotReuseLegacySuccessTimestamp() async {
        let provider = SharedUsageFixtureProvider()
        await provider.setPlan(#"{"isMerged":false}"#)
        let vm = makeViewModel(provider: provider)
        await vm.refresh()
        XCTAssertNotNil(vm.lastSuccessAt)
        await provider.setPlan(#"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY","includedUsageResetsAt":"1794873600000"}}"#)
        await provider.setFailures(prepaid: .transport)
        await vm.refresh()
        XCTAssertNil(vm.lastSuccessAt)
        XCTAssertEqual(vm.sharedUsage.snapshot?.weekly.lastSuccessAt, now)
    }

    func testSharedSuccessRetainsPeriodicUpdateChecks() async {
        let vm = makeViewModel(provider: SharedUsageFixtureProvider())
        await vm.refresh()
        let checked = expectation(description: "Successful shared refresh checks overdue app update")
        vm.updateCheckRunner = { checked.fulfill(); return .upToDate }
        vm.testHook_setLastUpdateCheckAt(.distantPast)
        await vm.refresh()
        await fulfillment(of: [checked], timeout: 1)
    }

    func testExplicitNonpersonalTransitionMatrixRetiresPersonalSharedWallet() async {
        for membership in ["team", "teams", "enterprise", "business", "future-scope"] {
            for profileStatus in [200, 404] {
                for detectorFails in [false, true] {
                    let scenario = "\(membership), profile \(profileStatus), detector failure \(detectorFails)"
                    let provider = SharedUsageFixtureProvider()
                    let network = SharedRefreshNetwork()
                    let vm = makeViewModel(provider: provider, network: network)
                    vm.ideCredentialProvider = { IDECredential(cookieHeader: "WorkosCursorSessionToken=ide-fixture", expiresAt: .distantFuture) }
                    await vm.refresh()
                    let previousCalls = await provider.calls.count
                    network.configure(membership: membership, profileStatus: profileStatus)
                    if detectorFails { await provider.setFailures(plan: .transport) }
                    await vm.refresh()
                    XCTAssertEqual(vm.sharedUsage.mode, .unsupported, scenario)
                    XCTAssertNil(vm.sharedUsage.snapshot, scenario)
                    XCTAssertNil(vm.sharedUsage.lastCompleteSuccessAt, scenario)
                    XCTAssertNil(vm.lastSuccessAt, scenario)
                    XCTAssertNil(vm.usageData, scenario)
                    let calls = await provider.calls.count
                    XCTAssertEqual(calls - previousCalls, 1, scenario)
                }
            }
        }
    }

    func testTeamSharedPlanNeverMixesPersonalWallet() async {
        let provider = SharedUsageFixtureProvider()
        let network = SharedRefreshNetwork(membership: "enterprise")
        let vm = makeViewModel(provider: provider, network: network)
        await vm.refresh()
        XCTAssertEqual(vm.sharedUsage.mode, .unsupported)
        XCTAssertNil(vm.sharedUsage.snapshot)
        XCTAssertNil(vm.usageData)
        let calls = await provider.calls
        XCTAssertEqual(calls, ["plan"])
    }
}

private final class SharedRefreshNetwork: @unchecked Sendable {
    private let lock = NSLock()
    private var storedRequests: [URLRequest] = []
    private var membership: String
    private var subject = "shared-subject"
    private var profileStatus = 200
    private var summaryStatus = 200
    private var omitsMembership = false
    init(membership: String = "pro") { self.membership = membership }
    func configure(membership: String? = nil, subject: String? = nil,
                   profileStatus: Int? = nil, summaryStatus: Int? = nil, omitsMembership: Bool? = nil) {
        lock.withLock {
            if let membership { self.membership = membership }
            if let subject { self.subject = subject }
            if let profileStatus { self.profileStatus = profileStatus }
            if let summaryStatus { self.summaryStatus = summaryStatus }
            if let omitsMembership { self.omitsMembership = omitsMembership }
        }
    }
    var requests: [URLRequest] { lock.withLock { storedRequests } }
    func respond(_ request: URLRequest) throws -> (HTTPURLResponse, Data) {
        let (membership, subject, profileStatus, summaryStatus, omitsMembership) = lock.withLock {
            storedRequests.append(request)
            return (self.membership, self.subject, self.profileStatus, self.summaryStatus, self.omitsMembership)
        }
        let status = request.url!.path == "/api/auth/me" ? profileStatus
            : (request.url!.path == "/api/usage-summary" ? summaryStatus : 200)
        let json: String
        switch request.url!.path {
        case "/api/auth/me": json = "{\"email\":\"fixture@example.com\",\"name\":\"Fixture\",\"sub\":\"\(subject)\"}"
        case "/api/usage-summary":
            let membershipField = omitsMembership ? "" : "\"membershipType\":\"\(membership)\","
            json = "{\(membershipField)\"individualUsage\":{\"plan\":{\"enabled\":true,\"used\":8,\"limit\":2000,\"remaining\":1992,\"totalPercentUsed\":0.4}}}"
        case "/api/usage": json = #"{"startOfMonth":"2026-11-01T00:00:00Z"}"#
        case "/api/dashboard/get-filtered-usage-events": json = #"{"usageEventsDisplay":[],"totalUsageEventsCount":0}"#
        case "/api/dashboard/teams": json = #"{"teams":[]}"#
        default: json = "{}"
        }
        return (HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, Data(json.utf8))
    }
}
