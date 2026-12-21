import AppKit
import XCTest
@testable import GrokMeter

@MainActor
final class AllowanceIntegrationTests: XCTestCase {
    private let owner = SharedUsageOwner(generation: 1, credentialDigest: "first", subjectDigest: "subject")

    private func storage() -> UserDefaults {
        let name = "AllowanceIntegrationTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    func testOnlyAcceptedWeeklyResponsesContributeEvenIfWalletFails() async throws {
        var fixture = SharedUsageUIFixture(prepaidFails: true)
        let api = SharedUsageUISequenceFixture(fixture)
        let controller = SharedUsageController(provider: api)
        let plan = try await api.fetchPlanInfo(cookieHeader: "")
        controller.acceptPlan(.success(plan), owner: owner, personalScope: true)
        _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { false })
        XCTAssertTrue(controller.history.observations.isEmpty)
        _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
        let one = controller.history
        XCTAssertEqual(one.observations.map(\.percentUsed), [25])
        XCTAssertFalse(controller.historyIsStale)
        fixture.weeklyFails = true
        fixture.prepaidFails = false
        await api.setFixture(fixture)
        _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
        XCTAssertEqual(controller.history, one)
        XCTAssertTrue(controller.historyIsStale)
        fixture.weeklyFails = false
        fixture.now.addTimeInterval(3600)
        await api.setFixture(fixture)
        _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
        XCTAssertEqual(controller.history, one)
    }

    func testRestoreOnlyAfterVerifiedSubjectAndPlanAndPurgeOnTransition() async throws {
        let store = AllowanceHistoryStore(defaults: storage())
        let api = SharedUsageUIFixture()
        let plan = try await api.fetchPlanInfo(cookieHeader: "")
        let renewed = SharedUsageOwner(generation: 2, credentialDigest: "new", subjectDigest: owner.subjectDigest)
        let other = SharedUsageOwner(generation: 3, credentialDigest: "new", subjectDigest: "other")
        for reason in ["account", "team", "plan", "monthly", "logout"] {
            let controller = SharedUsageController(provider: api, historyStore: store)
            controller.acceptPlan(.success(plan), owner: owner, personalScope: true)
            _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
            let app = SharedUsageController(provider: api, historyStore: store)
            app.acceptPlan(.success(plan), owner: renewed, personalScope: nil)
            XCTAssertTrue(app.history.observations.isEmpty)
            app.acceptPlan(.success(plan), owner: renewed, personalScope: true)
            XCTAssertEqual(app.history.observations.count, 1)
            XCTAssertTrue(app.historyIsStale)
            switch reason {
            case "account": app.acceptPlan(.success(plan), owner: other, personalScope: true)
            case "team": app.acceptPlan(.success(plan), owner: renewed, personalScope: false)
            case "monthly":
                let payload = #"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_MONTHLY"}}"#
                let monthly = try JSONDecoder().decode(GrokPlanInfoResponse.self, from: Data(payload.utf8))
                app.acceptPlan(.success(monthly), owner: renewed, personalScope: true)
            case "plan": app.acceptPlan(.success(plan), owner: renewed, personalScope: true, membership: "super")
            default:
                let vm = makeTestUsageViewModel(sharedUsage: app, defaults: storage())
                vm.keychainLoadHandler = { nil }
                vm.logout()
            }
            XCTAssertTrue(app.history.observations.isEmpty, reason)
            let next = SharedUsageController(provider: api, historyStore: store)
            next.acceptPlan(.success(plan), owner: owner, personalScope: true)
            XCTAssertTrue(next.history.observations.isEmpty, reason)
        }
    }

    func testIncompleteMetadataCannotDestroyTheLastVerifiedHistory() async throws {
        let api = SharedUsageUIFixture()
        let plan = try await api.fetchPlanInfo(cookieHeader: "")
        let store = AllowanceHistoryStore(defaults: storage())
        let controller = SharedUsageController(provider: api, historyStore: store)
        for partial in [
            #"{"isMerged":true}"#,
            #"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_UNSPECIFIED"}}"#,
            #"{"isMerged":true,"planInfo":{"includedUsagePeriod":"INCLUDED_USAGE_PERIOD_WEEKLY"}}"#
        ] {
            controller.acceptPlan(.success(plan), owner: owner, personalScope: true, membership: "premium")
            _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
            let history = controller.history
            XCTAssertFalse(history.observations.isEmpty)
            let metadata = try JSONDecoder().decode(GrokPlanInfoResponse.self, from: Data(partial.utf8))
            controller.acceptPlan(.success(metadata), owner: owner, personalScope: true, membership: "premium")
            _ = await controller.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
            let app = SharedUsageController(provider: api, historyStore: store)
            app.acceptPlan(.success(plan), owner: owner, personalScope: true, membership: "premium")
            XCTAssertEqual(app.history, history)
        }
    }

    func testFreshSubjectClearsSavedHistoryEvenIfFirstPlanCheckFails() async throws {
        let store = AllowanceHistoryStore(defaults: storage())
        let api = SharedUsageUIFixture()
        let plan = try await api.fetchPlanInfo(cookieHeader: "")
        let original = SharedUsageController(provider: api, historyStore: store)
        original.acceptPlan(.success(plan), owner: owner, personalScope: true)
        _ = await original.refresh(cookieHeader: "", owner: owner, isCurrent: { true })
        let app = SharedUsageController(provider: api, historyStore: store)
        let other = SharedUsageOwner(generation: 2, credentialDigest: "new", subjectDigest: "other")
        app.acceptPlan(.failure(GrokSharedAPIError.transport), owner: other, personalScope: nil)
        let next = SharedUsageController(provider: api, historyStore: store)
        next.acceptPlan(.success(plan), owner: owner, personalScope: true)
        XCTAssertTrue(next.history.observations.isEmpty)
    }

    func testBothViewsUseTheMeterClockAndUsageLinkFocusesThePlot() async throws {
        _ = NSApplication.shared
        let fixture = SharedUsageUIFixture(now: Date(timeIntervalSince1970: 1_750_000_000))
        let vm = await makeSharedUsageUIViewModel(fixture, test: self)
        vm.setShowsAllowanceHistory(true)
        let pop = MenuBarPopoverViewController(viewModel: vm, onLogin: {}, onSettings: {})
        _ = pop.view
        pop.updateUI()
        let root = SettingsTabViewController(viewModel: vm)
        let window = NSWindow(contentViewController: root)
        window.isReleasedWhenClosed = false
        defer { window.contentViewController = nil; window.close() }
        root.showRecentUsage(focusHistory: true)
        let usage = try XCTUnwrap(root.tabViewItems[root.selectedTabViewItemIndex].viewController as? SettingsUsageTabViewController)
        func all(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(all) }
        for view in [pop.view, usage.view] {
            let plot = try XCTUnwrap(all(view).first { $0.accessibilityLabel() == "Weekly allowance left, last 28 days" })
            XCTAssertTrue(plot.accessibilityValueDescription()?.contains("75% left") == true)
            if view === usage.view { XCTAssertTrue(window.firstResponder === plot) }
        }
    }

    func testChartChoiceIsIndependentOfDailyMetricAndVisibility() {
        let defaults = storage()
        let vm = makeTestUsageViewModel(defaults: defaults)
        XCTAssertFalse(vm.showsAllowanceHistory)
        vm.setWeeklyChartMetric(.usageUnits)
        vm.setShowsAllowanceHistory(true)
        vm.setWeeklyChartEnabled(false)
        let next = makeTestUsageViewModel(defaults: defaults)
        XCTAssertTrue(next.showsAllowanceHistory)
        XCTAssertFalse(next.weeklyChartEnabled)
        XCTAssertEqual(next.weeklyChartMetric, .usageUnits)
    }

    func testPlanChangeWhileAwaitingNetworkCannotAddOldReading() async throws {
        let api = SharedUsageUIFixture()
        let controller = SharedUsageController(provider: api, historyStore: AllowanceHistoryStore(defaults: storage()))
        let plan = try await api.fetchPlanInfo(cookieHeader: "")
        controller.acceptPlan(.success(plan), owner: owner, personalScope: true, membership: "premium")
        var requested = false
        let completed = await controller.refresh(cookieHeader: "", owner: owner) {
            if requested {
                controller.acceptPlan(.success(plan), owner: self.owner, personalScope: true, membership: "super")
            }
            requested = true
            return true
        }
        XCTAssertFalse(completed)
        XCTAssertTrue(controller.history.observations.isEmpty)
        XCTAssertNil(controller.snapshot)
    }

    func testPopoverModesHaveSameHeightAndLinkToUsageWhileDailySettingsSurvive() async throws {
        _ = NSApplication.shared
        let vm = await makeSharedUsageUIViewModel(activity: SharedActivityUIFixture(), test: self)
        let pop = MenuBarPopoverViewController(viewModel: vm, onLogin: {}, onSettings: {})
        _ = pop.view
        pop.updateUI()
        let size = pop.preferredContentSize
        let metric = vm.weeklyChartMetric
        let style = vm.weeklyChartStyle
        var opened = false
        pop.onAllowanceHistory = { opened = true }
        vm.setShowsAllowanceHistory(true)
        pop.updateUI()
        XCTAssertEqual(size, pop.preferredContentSize)
        func all(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(all) }
        let chart = try XCTUnwrap(all(pop.view).compactMap { $0 as? AllowanceHistoryView }.first)
        XCTAssertFalse(chart.isHiddenOrHasHiddenAncestor)
        XCTAssertTrue(all(pop.view).contains { ($0 as? NSTextField)?.stringValue == "25% used" })
        XCTAssertTrue(all(chart).contains { $0.accessibilityValueDescription()?.contains("75% left") == true })
        let button = try XCTUnwrap(all(chart).compactMap { $0 as? NSButton }.first)
        button.performClick(nil)
        XCTAssertTrue(opened)
        vm.setWeeklyChartEnabled(false)
        pop.updateUI()
        let settings = SettingsUsageTabViewController(viewModel: vm)
        let expanded = try XCTUnwrap(all(settings.view).compactMap { $0 as? AllowanceHistoryView }.first)
        XCTAssertFalse(expanded.isHiddenOrHasHiddenAncestor)
        vm.setRecentUsageTimeZone(.utc)
        settings.updateUI()
        XCTAssertEqual(vm.allowanceHistoryTimeZone.secondsFromGMT(), 0)
        vm.setWeeklyChartEnabled(true)
        vm.setShowsAllowanceHistory(false)
        pop.updateUI()
        XCTAssertEqual(size, pop.preferredContentSize)
        XCTAssertEqual(metric, vm.weeklyChartMetric)
        XCTAssertEqual(style, vm.weeklyChartStyle)
        vm.logout()
        settings.updateUI()
        XCTAssertTrue(expanded.isHiddenOrHasHiddenAncestor)
    }

    func testSwitchIsReachableEvenWhenDailyRequestFailed() async throws {
        _ = NSApplication.shared
        let vm = await makeSharedUsageUIViewModel(test: self)
        vm.sharedActivity.recordFailure()
        let pop = MenuBarPopoverViewController(viewModel: vm, onLogin: {}, onSettings: {})
        _ = pop.view
        pop.updateUI()
        func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        let selection = try XCTUnwrap(views(pop.view).compactMap { $0 as? NSSegmentedControl }.first { $0.accessibilityLabel() == "Popover chart" })
        XCTAssertFalse(selection.isHiddenOrHasHiddenAncestor)
        selection.selectedSegment = 1
        selection.sendAction(selection.action, to: selection.target)
        pop.updateUI()
        XCTAssertTrue(vm.showsAllowanceHistory)
        XCTAssertEqual(pop.preferredContentSize.width, 300, accuracy: 1)
        XCTAssertFalse(views(pop.view).contains { ($0 as? NSTextField)?.stringValue.contains("Daily activity unavailable") == true && !$0.isHiddenOrHasHiddenAncestor })
        vm.setWeeklyChartEnabled(false)
        pop.updateUI()
        XCTAssertTrue(selection.isHiddenOrHasHiddenAncestor)
    }
}
