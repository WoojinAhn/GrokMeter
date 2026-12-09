import XCTest
@testable import GrokMeter

final class SplitUsageAlertsTests: XCTestCase {
    private let owner = SplitAlertOwnership(accountDigest: "account", requestPlanScope: "personal-pro", generation: 1)
    private func sample(_ revision: UInt64, included: Double? = 0, grok: Double? = 0,
                        other: Double? = 0, paid: Double? = nil, cap: Double? = nil,
                        enabled: Bool? = nil, time: TimeInterval? = nil, reset: Bool = false) -> SplitUsageObservation {
        SplitUsageObservation(ownership: owner, revision: revision,
            timestamp: Date(timeIntervalSince1970: time ?? Double(revision) * 60),
            includedCents: included, grokPercent: grok, otherPercent: other,
            paidCents: paid, paidCapCents: cap, paidEnabled: enabled, continuityReset: reset)
    }

    func testReadablePercentagesDoNotRoundThresholdDecisions() {
        var engine = SplitUsageAlertEngine()
        var policy = SplitAlertPolicy()
        policy.targets = [.grok]
        policy.thresholdsByScope = [.grok: .init(warning: 95, critical: 100)]
        let below = engine.accept(sample(1, grok: 99.99), policy: policy)
        XCTAssertEqual(below.thresholds.first?.level, .warning)
        XCTAssertEqual(below.thresholds.first?.percent, 99.99)
        XCTAssertEqual(SplitUsageNotificationComposer.compose(thresholds: below.thresholds, bold: nil)?.title,
                       "Grok Models <100.0% · Warning")
        let above = engine.accept(sample(2, grok: 100.01), policy: policy)
        XCTAssertEqual(above.thresholds.first?.level, .critical)
        XCTAssertEqual(above.thresholds.first?.percent, 100.01)
        XCTAssertEqual(SplitUsageNotificationComposer.compose(thresholds: above.thresholds, bold: nil)?.title,
                       "Grok Models >100.0% · Critical")
    }

    func testCredentialRenewalPreservesCycleHighWater() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, grok: 50), policy: .init())
        var renewed = sample(2, grok: 40)
        renewed.ownership.generation = 2
        XCTAssertNil(engine.accept(renewed, policy: .init()).jump)
        var next = sample(3, grok: 56)
        next.ownership.generation = 2
        XCTAssertEqual(engine.accept(next, policy: .init()).jump?.deltas[.grok], 6)
    }

    func testThresholdNormalizerPreservesUpperPairAndRoundsToSteps() {
        let upper = SplitAlertPolicy.normalizeThresholds(warning: 95, critical: 100)
        XCTAssertEqual(upper.warning, 95)
        XCTAssertEqual(upper.critical, 100)
        let rounded = SplitAlertPolicy.normalizeThresholds(warning: 83, critical: 92)
        XCTAssertEqual(rounded.warning, 85)
        XCTAssertEqual(rounded.critical, 90)
    }

    func testIndependentThresholdPairsAndCompatibilityFallback() {
        var engine = SplitUsageAlertEngine()
        var policy = SplitAlertPolicy()
        policy.thresholdsByScope = [.grok: .init(warning: 60, critical: 70),
                                    .other: .init(warning: 90, critical: 95)]
        let batch = engine.accept(sample(1, grok: 75, other: 85, paid: 85, cap: 100, enabled: true), policy: policy)
        XCTAssertEqual(Set(batch.thresholds.map(\.scope)), [.grok, .onDemand])
        XCTAssertEqual(batch.thresholds.first { $0.scope == .grok }?.level, .critical)
        XCTAssertEqual(batch.thresholds.first { $0.scope == .onDemand }?.level, .warning)
        XCTAssertEqual(batch.thresholds.first { $0.scope == .onDemand }?.body,
                       "$0.85 of $1.00 · alert at 80%")
        XCTAssertEqual(batch.thresholds.first { $0.scope == .grok }?.percent, 75)
        XCTAssertEqual(batch.thresholds.first { $0.scope == .grok }?.body, "Your critical level is 70%.")
    }

    func testEffectiveThresholdComparisonIgnoresShadowedLegacyValues() {
        var policy = SplitAlertPolicy()
        var explicit = policy
        explicit.thresholdsByScope = Dictionary(uniqueKeysWithValues:
            [SplitAlertScope.grok, .other, .onDemand].map { ($0, .init(warning: 80, critical: 90)) })
        XCTAssertTrue(policy.hasSameThresholds(as: explicit))
        policy = explicit
        explicit.warning = 20
        explicit.critical = 30
        XCTAssertTrue(policy.hasSameThresholds(as: explicit))
        explicit.thresholdsByScope[.other] = .init(warning: 85, critical: 95)
        XCTAssertFalse(policy.hasSameThresholds(as: explicit))
    }

    func testScopePairNormalizesAndRoundTrips() throws {
        let pair = SplitAlertThresholds(warning: 83, critical: 82)
        XCTAssertEqual(pair.warning, 85)
        XCTAssertEqual(pair.critical, 90)
        XCTAssertEqual(try JSONDecoder().decode(SplitAlertThresholds.self, from: JSONEncoder().encode(pair)), pair)
    }

    func testExactIndependentJumpEdges() {
        for (cents, pp, expected) in [(4.99, 4.99, 0), (5.0, 0.0, 1), (0.0, 5.0, 1),
                                      (29.99, 14.99, 1), (30.0, 0.0, 2), (0.0, 15.0, 2)] {
            var engine = SplitUsageAlertEngine()
            XCTAssertNil(engine.accept(sample(1), policy: .init()).jump)
            XCTAssertEqual(engine.accept(sample(2, included: cents, grok: pp), policy: .init()).jump?.tier ?? 0, expected)
        }
    }

    func testFractionalPercentagePointBoundariesUseSourcePrecision() {
        let cases: [(Double, Double, Int, Double?)] = [
            (7.7, 12.7, 1, 5),
            (1.002, 16.002, 2, 15),
            (7.7, 12.699, 0, nil),
            (1.002, 16.001, 1, 14.999),
        ]
        for (start, end, expectedTier, expectedDelta) in cases {
            for scope in [SplitAlertScope.grok, .other] {
                var engine = SplitUsageAlertEngine()
                var previous = sample(1)
                var current = sample(2)
                if scope == .grok {
                    previous.grokPercent = start
                    current.grokPercent = end
                } else {
                    previous.otherPercent = start
                    current.otherPercent = end
                }
                _ = engine.accept(previous, policy: .init())
                let jump = engine.accept(current, policy: .init()).jump
                XCTAssertEqual(jump?.tier ?? 0, expectedTier, "\(scope): \(start) to \(end)")
                XCTAssertEqual(jump?.deltas[scope], expectedDelta, "\(scope): \(start) to \(end)")
            }
        }
    }

    func testAggregateIncludedJumpHasNoInventedPoolAttribution() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, included: 100), policy: .init())
        let jump = engine.accept(sample(2, included: 140, grok: 1, other: 1), policy: .init()).jump
        XCTAssertEqual(jump?.tier, 2)
        XCTAssertEqual(jump?.deltas[.included], 40)
        XCTAssertEqual(jump?.title, "Included usage increased")
        XCTAssertEqual(jump?.body, "+$0.40 since last refresh")
        XCTAssertFalse(jump?.body.contains("allocation") == true)
    }

    func testTinyIncludedCompanionCannotHeadlineGrokIncrease() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, included: 100, grok: 10), policy: .init())
        let jump = engine.accept(sample(2, included: 101, grok: 25), policy: .init()).jump
        XCTAssertEqual(jump?.tier, 2)
        XCTAssertEqual(jump?.title, "Grok Models increased")
        XCTAssertEqual(jump?.body, "Last refresh 10.0% → now 25.0%")
    }

    func testHighWaterCorrectionDoesNotTurnSixPointsIntoSixteen() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, grok: 50), policy: .init())
        XCTAssertNil(engine.accept(sample(2, grok: 40), policy: .init()).jump)
        let jump = engine.accept(sample(3, grok: 56), policy: .init()).jump
        XCTAssertEqual(jump?.tier, 1)
        XCTAssertEqual(jump?.deltas[.grok], 6)
        XCTAssertTrue(jump?.correctedScopes.contains(.grok) == true)
        XCTAssertEqual(jump?.body, "Previous peak 50.0% → now 56.0%")
        XCTAssertFalse(jump?.body.contains("since last refresh") == true)
    }

    func testResetAndLongGapRetainHighWaterButBreakContinuity() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, grok: 50), policy: .init())
        XCTAssertNil(engine.accept(sample(2, grok: 40, reset: true), policy: .init()).jump)
        XCTAssertEqual(engine.accept(sample(3, grok: 56), policy: .init()).jump?.deltas[.grok], 6)
        XCTAssertNil(engine.accept(sample(4, grok: 80, time: 1000), policy: .init()).jump)
        XCTAssertEqual(engine.accept(sample(5, grok: 85, time: 1060), policy: .init()).jump?.tier, 1)
    }

    func testMissingResetsOnlyItsSignalAndDuplicateRevisionDoesNotReplay() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, grok: 20, other: 20), policy: .init())
        XCTAssertEqual(engine.accept(sample(2, grok: nil, other: 25), policy: .init()).jump?.tier, 1)
        XCTAssertNil(engine.accept(sample(3, grok: 50, other: 25), policy: .init()).jump)
        XCTAssertNil(engine.accept(sample(3, grok: 80, other: 80), policy: .init()).jump)
    }

    func testExplicitFailureOrWakeResetAndInvalidReturnOnlyBaseline() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, included: 100, grok: 40), policy: .init())
        engine.resetContinuity()
        XCTAssertNil(engine.accept(sample(2, included: 200, grok: 55), policy: .init()).jump)
        _ = engine.accept(sample(3, included: .nan, grok: -1), policy: .init())
        XCTAssertNil(engine.accept(sample(4, included: 300, grok: 70), policy: .init()).jump)
    }

    func testPlanChangeResetsHighWaterAndOnlyEnabledPaidBudgetThresholdsQualify() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, grok: 90), policy: .init())
        var changed = sample(2, grok: 40, paid: 100, cap: 100, enabled: false)
        changed.ownership.requestPlanScope = "different-plan"
        let first = engine.accept(changed, policy: .init())
        XCTAssertNil(first.jump)
        XCTAssertTrue(first.thresholds.isEmpty)
        changed.revision = 3
        changed.grokPercent = 55
        changed.timestamp = changed.timestamp.addingTimeInterval(60)
        XCTAssertEqual(engine.accept(changed, policy: .init()).jump?.tier, 2)
    }

    func testPaidZeroWithoutCapAndDisabledResidualAndCapTransition() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, paid: 0, enabled: true), policy: .init())
        let jump = engine.accept(sample(2, paid: 30, enabled: true), policy: .init()).jump
        XCTAssertEqual(jump?.tier, 2)
        XCTAssertEqual(jump?.body, "+$0.30 since last refresh")
        XCTAssertNil(engine.accept(sample(3, paid: 100, enabled: false), policy: .init()).jump)
        XCTAssertNil(engine.accept(sample(4, paid: 200, cap: 1000, enabled: true), policy: .init()).jump)
        XCTAssertNil(engine.accept(sample(5, paid: 230, cap: 2000, enabled: true), policy: .init()).jump)
    }

    func testSmallPaidCapAllowsRelativeAlternative() {
        var engine = SplitUsageAlertEngine()
        _ = engine.accept(sample(1, paid: 0, cap: 10, enabled: true), policy: .init())
        XCTAssertEqual(engine.accept(sample(2, paid: 1.5, cap: 10, enabled: true), policy: .init()).jump?.tier, 2)
    }

    func testThresholdsAreIndependentAndCriticalCoversWarning() {
        var engine = SplitUsageAlertEngine()
        let batch = engine.accept(sample(1, grok: 95, other: 85, paid: 90, cap: 100, enabled: true), policy: .init())
        XCTAssertEqual(batch.thresholds.count, 3)
        let grok = batch.thresholds.first { $0.scope == .grok }
        XCTAssertEqual(grok?.level, .critical)
        XCTAssertEqual(grok?.coveredIdentities.count, 2)
        XCTAssertEqual(grok?.percent, 95)
        XCTAssertTrue(grok?.body.contains("90%") == true)
    }

    func testMasterOffDoesNotDisableBoldAndTargetsDoNotGateJumps() {
        var engine = SplitUsageAlertEngine()
        let policy = SplitAlertPolicy(thresholdsEnabled: false, targets: [], bold: true)
        _ = engine.accept(sample(1), policy: policy)
        let batch = engine.accept(sample(2, included: 40, grok: 95), policy: policy)
        XCTAssertTrue(batch.thresholds.isEmpty)
        XCTAssertEqual(batch.boldJump?.tier, 2)
    }
}
