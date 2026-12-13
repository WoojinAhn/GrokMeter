import Foundation

/// Scoped by the view model to one owner and one weekly period.
struct SharedItemJumpTracker {
    struct Jump {
        let tier: JumpEvent.Tier
        let model: String?
        let tokens: Int
        let points: Double
    }

    private var baseline: Date?
    private var seen = Set<String>()

    mutating func seedIfNeeded(_ entries: [RecentUsageEntry], through: Date) {
        guard baseline == nil else { return }
        baseline = through
        seen = Set(entries.compactMap(\.billingItemID))
    }

    mutating func accept(_ entries: [RecentUsageEntry], calibration: SharedAllowanceCalibration) -> [Jump] {
        guard let baseline else {
            seedIfNeeded(entries, through: calibration.through)
            return []
        }
        // Compare hundredths of a percentage point before division. A binary
        // quotient can put an exact 0.08% or 0.10% just below its threshold.
        guard let reported = calibration.weekly.percentUsed,
              let percent = Decimal(string: String(reported), locale: Locale(identifier: "en_US_POSIX")) else { return [] }
        let total = Decimal(calibration.includedTokens)
        // Keep the initial cutoff fixed so delayed records can arrive out of order.
        return entries.compactMap { entry in
            guard let id = entry.billingItemID, !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  entry.date > baseline,
                  let tokens = entry.tokens, let points = calibration.percentagePoints(for: entry),
                  tokens > 0, seen.insert(id).inserted else { return nil }
            let weighted = percent * Decimal(tokens) * 100
            guard weighted >= 8 * total else { return nil }
            return Jump(tier: weighted >= 10 * total ? .two : .one, model: entry.model, tokens: tokens, points: points)
        }
    }
}
