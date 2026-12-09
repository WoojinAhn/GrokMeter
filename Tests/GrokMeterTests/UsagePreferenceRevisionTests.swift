import XCTest
@testable import GrokMeter

@MainActor
final class UsagePreferenceRevisionTests: XCTestCase {
    private let preferenceKeys = [
        "popoverValueMode", "estimatedLimitsEnabled", "estimateExplanationSeen",
        "splitAlertThresholds", "warningThreshold", "criticalThreshold", "splitAlertTargets"
    ]

    private func withCleanPreferences(_ body: () throws -> Void) rethrows {
        let defaults = UserDefaults.standard
        let saved = Dictionary(uniqueKeysWithValues: preferenceKeys.map { ($0, defaults.object(forKey: $0)) })
        for key in preferenceKeys { defaults.removeObject(forKey: key) }
        defer {
            for key in preferenceKeys {
                if let value = saved[key] ?? nil { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        try body()
    }

    func testDisplayDefaultsAndPersistenceAreIndependentOfAlertSettings() {
        withCleanPreferences {
            let vm = makeTestUsageViewModel()
            XCTAssertEqual(vm.popoverValueMode, .both)
            XCTAssertFalse(vm.estimatedLimitsEnabled)
            XCTAssertFalse(vm.estimateExplanationSeen)
            let original = vm.splitThresholds(for: .other)
            vm.setPopoverValueMode(.dollars)
            vm.setEstimatedLimitsEnabled(true)
            vm.markEstimateExplanationSeen()
            let restored = makeTestUsageViewModel()
            XCTAssertEqual(restored.popoverValueMode, .dollars)
            XCTAssertTrue(restored.estimatedLimitsEnabled)
            XCTAssertTrue(restored.estimateExplanationSeen)
            XCTAssertEqual(restored.splitThresholds(for: .other), original)
        }
    }

    func testExistingSharedThresholdsMigrateOnceToIndependentScopes() {
        withCleanPreferences {
            let defaults = UserDefaults.standard
            defaults.set(60, forKey: "warningThreshold")
            defaults.set(85, forKey: "criticalThreshold")
            defaults.set(["cursor"], forKey: "splitAlertTargets")
            let vm = makeTestUsageViewModel()
            for scope in [SplitAlertScope.grok, .other, .onDemand] {
                XCTAssertEqual(vm.splitThresholds(for: scope), SplitAlertThresholds(warning: 60, critical: 85))
            }
            XCTAssertEqual(vm.splitAlertTargets, [.grok])
            vm.setSplitCriticalThreshold(90, for: .grok)
            vm.setSplitWarningThreshold(65, for: .grok)
            vm.setWarningThreshold(70)
            let restored = makeTestUsageViewModel()
            XCTAssertEqual(restored.splitThresholds(for: .grok), SplitAlertThresholds(warning: 65, critical: 90))
            XCTAssertEqual(restored.splitThresholds(for: .other), SplitAlertThresholds(warning: 60, critical: 85))
            XCTAssertEqual(restored.splitThresholds(for: .onDemand), SplitAlertThresholds(warning: 60, critical: 85))
            XCTAssertEqual(restored.warningThreshold, 70)
            XCTAssertEqual(restored.splitAlertTargets, [.grok])
        }
    }

    func testEstimateToggleDoesNotResetDisplayOrAcknowledgement() {
        withCleanPreferences {
            let vm = makeTestUsageViewModel()
            vm.setPopoverValueMode(.percent)
            vm.markEstimateExplanationSeen()
            vm.setEstimatedLimitsEnabled(true)
            vm.setEstimatedLimitsEnabled(false)
            let restored = makeTestUsageViewModel()
            XCTAssertEqual(restored.popoverValueMode, .percent)
            XCTAssertFalse(restored.estimatedLimitsEnabled)
            XCTAssertTrue(restored.estimateExplanationSeen)
        }
    }

    func testMalformedScopeDoesNotDiscardAnotherSavedPair() {
        withCleanPreferences {
            let defaults = UserDefaults.standard
            defaults.set(60, forKey: "warningThreshold")
            defaults.set(85, forKey: "criticalThreshold")
            defaults.set(["cursor": ["warning": 30, "critical": 50], "other": "invalid"],
                         forKey: "splitAlertThresholds")
            let vm = makeTestUsageViewModel()
            XCTAssertEqual(vm.splitThresholds(for: .grok), SplitAlertThresholds(warning: 30, critical: 50))
            XCTAssertEqual(vm.splitThresholds(for: .other), SplitAlertThresholds(warning: 60, critical: 85))
            vm.setSplitThresholds(SplitAlertThresholds(warning: 90, critical: 95), for: .included)
            XCTAssertNil(vm.splitAlertThresholds[.included])
        }
    }
}
