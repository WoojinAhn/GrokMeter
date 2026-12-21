import Foundation

struct AllowanceObservation: Codable, Equatable, Sendable {
    let observedAt: Date
    let period: UsageCycle
    let percentUsed: Double

    fileprivate var isValid: Bool {
        (0...100).contains(percentUsed) && period.start >= .distantPast && period.end <= .distantFuture
            && period.start <= observedAt && observedAt < period.end
    }

    fileprivate var utcHour: Double { floor(observedAt.timeIntervalSince1970 / 3_600) }
}

struct AllowanceBucket: Equatable, Sendable {
    let start: Date
    let end: Date
    let observation: AllowanceObservation?
    let resetAt: Date?
}

struct AllowanceHistory: Equatable, Sendable {
    private static let hours = 28 * 24
    fileprivate static let duration = TimeInterval(hours * 3_600)
    fileprivate static let maximumCount = 2 * (hours + 1) + 28
    private(set) var observations: [AllowanceObservation] = []
    // A temporary clock rollback must not let the next refresh overwrite later readings.
    fileprivate var deferred: [AllowanceObservation] = []

    fileprivate var stored: [AllowanceObservation] {
        deferred.isEmpty ? observations : Array((observations + deferred).suffix(Self.maximumCount))
    }

    init() {}

    mutating func record(_ sample: AllowanceObservation) {
        guard sample.isValid else { return }
        if let first = deferred.first, first.observedAt <= sample.observedAt {
            let due = deferred.prefix { $0.observedAt <= sample.observedAt }
            deferred.removeFirst(due.count)
            for reading in due { append(reading) }
        }
        append(sample)
    }

    private mutating func append(_ sample: AllowanceObservation) {
        if let last = observations.last {
            guard sample.observedAt >= last.observedAt else { return }
            // A moving 12-hour edge can bisect a UTC hour. Keep its first and last readings per cycle.
            if sample.observedAt == last.observedAt {
                observations.removeLast()
            } else if last.period == sample.period, last.utcHour == sample.utcHour,
                      let previous = observations.dropLast().last,
                      previous.period == last.period, previous.utcHour == last.utcHour {
                observations.removeLast()
            }
        }
        let cutoff = sample.observedAt.addingTimeInterval(-Self.duration)
        while let oldest = observations.first, oldest.observedAt < cutoff { observations.removeFirst() }
        if observations.count == Self.maximumCount { observations.removeFirst() }
        observations.append(sample)
    }

    func buckets(at now: Date) -> [AllowanceBucket] {
        let start = now.addingTimeInterval(-Self.duration)
        let samples = stored.filter { $0.observedAt >= start && $0.observedAt <= now }
        var boundaries: Set<Date> = []
        var resets: Set<Date> = []
        for (previous, next) in zip(samples, samples.dropFirst()) {
            let boundary = next.period.start
            // Preserve both sides of a period change, but only label a confirmed reset.
            if previous.observedAt < boundary {
                boundaries.insert(boundary)
                if previous.period.end == boundary { resets.insert(boundary) }
            }
        }
        let halfDays = (0...(Self.hours / 12)).map { now.addingTimeInterval(-Double($0) * 43_200) }
        var edges = boundaries.union(halfDays).sorted()
        // A new period starting exactly now has one point and no elapsed width yet.
        if boundaries.contains(now) { edges.append(now) }
        var index = 0
        return edges.indices.dropFirst().map { edge in
            let left = edges[edge - 1], right = edges[edge]
            var latest: AllowanceObservation?
            while index < samples.count && (samples[index].observedAt < right || edge == edges.count - 1) {
                latest = samples[index]
                index += 1
            }
            return AllowanceBucket(start: left, end: right, observation: latest,
                                   resetAt: resets.contains(left) ? left : nil)
        }
    }
}

struct AllowanceHistoryScope: Codable, Equatable, Sendable {
    let account: String
    let plan: String

    static func accountKey(_ subjectDigest: String) -> String {
        UsageRevisionIdentity.digest("allowance:\(subjectDigest)")
    }

    init(subjectDigest: String, tier: String) {
        account = Self.accountKey(subjectDigest)
        plan = UsageRevisionIdentity.digest("\(account):weekly:\(tier.lowercased())")
    }
}

@MainActor
final class AllowanceHistoryStore {
    private struct Envelope: Codable {
        let scope: AllowanceHistoryScope
        let observations: [AllowanceObservation]
    }

    private static let key = "allowanceHistory.v1"
    private static let maximumBytes = 256 * 1_024
    private let defaults: UserDefaults

    init(defaults: UserDefaults) { self.defaults = defaults }

    // A verified subject can change before any plan metadata is available.
    func discardIfOwnerChanged(subjectDigest: String) {
        struct Header: Decodable { let scope: AllowanceHistoryScope }
        guard let data = defaults.data(forKey: Self.key) else { return }
        guard data.count <= Self.maximumBytes, let header = try? JSONDecoder().decode(Header.self, from: data),
              header.scope.account == AllowanceHistoryScope.accountKey(subjectDigest) else {
            clear()
            return
        }
    }

    func load(scope: AllowanceHistoryScope, now: Date) -> AllowanceHistory {
        guard defaults.object(forKey: Self.key) != nil else { return .init() }
        guard let data = defaults.data(forKey: Self.key),
              data.count <= Self.maximumBytes,
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              envelope.scope == scope, envelope.observations.count <= AllowanceHistory.maximumCount,
              envelope.observations.allSatisfy(\.isValid) else {
            clear()
            return .init()
        }
        var history = AllowanceHistory()
        let cutoff = now.addingTimeInterval(-AllowanceHistory.duration)
        for sample in envelope.observations where sample.observedAt >= cutoff {
            if sample.observedAt <= now { history.record(sample) }
            else if sample.observedAt <= now.addingTimeInterval(AllowanceHistory.duration) {
                history.deferred.append(sample)
            }
        }
        if history.stored != envelope.observations { save(history, scope: scope) }
        return history
    }

    func save(_ history: AllowanceHistory, scope: AllowanceHistoryScope) {
        let envelope = Envelope(scope: scope, observations: history.stored)
        guard !envelope.observations.isEmpty,
              let data = try? JSONEncoder().encode(envelope), data.count <= Self.maximumBytes else {
            clear()
            return
        }
        defaults.set(data, forKey: Self.key)
    }

    func clear() { defaults.removeObject(forKey: Self.key) }
}
