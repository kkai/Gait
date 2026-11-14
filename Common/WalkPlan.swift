import Foundation

/// A guided walk: what kind, how its time divides into phases, and how the
/// minutes of a finished walk are counted.
///
/// Pure Foundation, so the arithmetic can be checked with bare `swiftc`
/// (`tools/verify_walk`), and so the Live Activity in the widget extension can
/// draw the same phase bar the app does from the same value.
///
/// **What 100 means.** Researchers use about 100 steps a minute as the cadence
/// at which walking becomes moderate effort (Tudor-Locke et al., CADENCE-Adults,
/// 2019). The app shows the number for what it is — steps a minute — and makes
/// no claim about what walking at it does for anyone.
nonisolated struct WalkPlan: Codable, Hashable, Sendable {

    nonisolated enum Kind: String, Codable, Hashable, Sendable {
        /// Alternating three minutes brisk and three minutes easy, the shape of
        /// interval walking as studied in Japan (Nose et al., 2007).
        case intervals
        /// One continuous brisk walk.
        case brisk
    }

    nonisolated enum Pace: String, Codable, Hashable, Sendable {
        case brisk
        case easy

        var title: String {
            switch self {
            case .brisk: "Brisk"
            case .easy: "Easy"
            }
        }
    }

    nonisolated struct Phase: Codable, Hashable, Sendable {
        var pace: Pace
        /// Seconds from the start of the walk.
        var start: TimeInterval
        var duration: TimeInterval
        /// 1-based. Every phase of a brisk walk is round 1.
        var round: Int

        var end: TimeInterval { start + duration }
    }

    var kind: Kind
    /// Rounds for intervals, minutes for a brisk walk.
    var length: Int

    /// The steps-a-minute line the walk is measured against.
    static let briskCadence = 100
    /// One interval phase.
    static let intervalPhase: TimeInterval = 3 * 60
    /// How long a brisk phase may sit under the line before the gentle nudge.
    static let nudgeAfter: TimeInterval = 20

    static let intervalRounds = [3, 4, 5]
    static let briskMinutes = [10, 20, 30]

    static func intervals(rounds: Int) -> WalkPlan {
        WalkPlan(kind: .intervals, length: max(1, rounds))
    }

    static func brisk(minutes: Int) -> WalkPlan {
        WalkPlan(kind: .brisk, length: max(1, minutes))
    }

    /// What a fresh install offers first: five rounds, half an hour.
    static let standard = WalkPlan.intervals(rounds: 5)

    // MARK: - Phases

    var phases: [Phase] {
        switch kind {
        case .brisk:
            return [Phase(pace: .brisk, start: 0, duration: TimeInterval(length) * 60, round: 1)]
        case .intervals:
            var result: [Phase] = []
            for round in 1...length {
                let base = TimeInterval(round - 1) * 2 * Self.intervalPhase
                result.append(Phase(pace: .brisk, start: base, duration: Self.intervalPhase, round: round))
                result.append(Phase(pace: .easy, start: base + Self.intervalPhase,
                                    duration: Self.intervalPhase, round: round))
            }
            return result
        }
    }

    var duration: TimeInterval { phases.last?.end ?? 0 }

    var rounds: Int { kind == .intervals ? length : 1 }

    /// The phase under way `elapsed` seconds in, or nil before the start and
    /// from the end on. A boundary belongs to the phase it opens.
    func phaseIndex(at elapsed: TimeInterval) -> Int? {
        guard elapsed >= 0, elapsed < duration else { return nil }
        return phases.firstIndex { elapsed >= $0.start && elapsed < $0.end }
    }

    func phase(at elapsed: TimeInterval) -> Phase? {
        phaseIndex(at: elapsed).map { phases[$0] }
    }

    /// Seconds into the walk at which the pace changes: every phase start after
    /// the first. These are the moments a cue is owed.
    var changes: [TimeInterval] {
        phases.dropFirst().map(\.start)
    }

    // MARK: - Words

    var title: String {
        switch kind {
        case .intervals: "Interval walk"
        case .brisk: "Brisk walk"
        }
    }

    /// "5 rounds · 30 min", "20 min".
    var subtitle: String {
        let minutes = Int(duration / 60)
        switch kind {
        case .intervals: return "\(length) rounds · \(minutes) min"
        case .brisk: return "\(minutes) min"
        }
    }

    // MARK: - Counting a finished walk

    /// What a walk's minute-by-minute steps add up to.
    nonisolated struct MinuteSummary: Equatable, Sendable {
        /// Minutes with at least `briskCadence` steps in them, anywhere in the walk.
        var minutesAtCadence: Int
        /// Average steps a minute over the brisk phases' whole minutes, or nil
        /// when the walk ended before a brisk minute was complete.
        var briskCadence: Int?
    }

    /// Counts a walk from its steps per whole minute, `stepsPerMinute[i]`
    /// covering seconds `60 i ..< 60 (i + 1)` of the walk.
    ///
    /// Whole minutes only: a pedometer bucket is a minute, and a half minute at
    /// a brisk pace would otherwise count as a slow whole one. Intervals are
    /// three whole minutes, so their phases fall on minute boundaries.
    func summarize(stepsPerMinute: [Int]) -> MinuteSummary {
        let atCadence = stepsPerMinute.filter { $0 >= Self.briskCadence }.count

        var briskSteps = 0
        var briskMinuteCount = 0
        for (minute, steps) in stepsPerMinute.enumerated() {
            let middle = TimeInterval(minute) * 60 + 30
            if phase(at: middle)?.pace == .brisk {
                briskSteps += steps
                briskMinuteCount += 1
            }
        }
        let average = briskMinuteCount > 0
            ? Int((Double(briskSteps) / Double(briskMinuteCount)).rounded())
            : nil
        return MinuteSummary(minutesAtCadence: atCadence, briskCadence: average)
    }
}

/// One finished walk, as the log keeps it.
///
/// Steps, distance and minutes only. A walk is pedometer data, never a Health
/// measurement, so it may sit in the App Group beside today's count.
nonisolated struct WalkRecord: Codable, Hashable, Identifiable, Sendable {
    var id: UUID = UUID()
    var plan: WalkPlan
    var start: Date
    var end: Date
    var steps: Int
    /// Metres, when the device reports distance.
    var distance: Double?
    var minutesAtCadence: Int
    var briskCadence: Int?

    /// Ended at or after the planned time, rather than early.
    var completed: Bool {
        end.timeIntervalSince(start) >= plan.duration - 1
    }

    var minutes: Int {
        Int((end.timeIntervalSince(start) / 60).rounded())
    }
}
