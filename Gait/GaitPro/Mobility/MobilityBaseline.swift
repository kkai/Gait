// Pro-only. Compiled out of the free app entirely; see `MobilityStore`.
#if GAITPRO
import Foundation

/// "Your usual" for one metric, and whether the last two weeks differ from it
/// by more than the measurement can tell apart.
///
/// Apple's Health app plots these metrics but never says whether a change is
/// real. Apple *does* publish a minimum detectable change for some of them,
/// so the honest question is answerable: is the recent level further from the
/// reader's own usual level than that? Nothing here compares the reader with
/// anyone else, or with any threshold, and nothing says whether a change is
/// good or bad.
///
/// - **Usual** is the median of daily values from 15 to 70 days ago (eight
///   weeks, with a gap so the recent days are not inside their own baseline).
/// - **Lately** is the median of the last 14 days.
/// - Medians, because a single odd day (a hike, an injury, a day carrying a
///   bag) should not move either.
/// - Each window needs at least `minimumDays` days with a value.
///
/// Pure Foundation, checked by `tools/verify_baseline`.
nonisolated struct MobilityBaseline: Equatable, Sendable {

    enum Verdict: Equatable, Sendable {
        /// The difference is at least Apple's minimum detectable change.
        case higher
        case lower
        /// Under the minimum detectable change.
        case withinUsual
        /// Apple publishes no minimum detectable change for this metric, or
        /// its figure is too coarse to be useful, so no call is made.
        case noCall
    }

    let metric: MobilityMetric
    let usual: Double
    let lately: Double
    let verdict: Verdict

    var difference: Double { lately - usual }

    static let recentDays = 14
    static let usualFrom = 15
    static let usualTo = 70
    static let minimumDays = 5
    /// How much history `MobilityStore` has to load for a baseline.
    static let daysNeeded = usualTo + 1

    /// The metrics a verdict is ever given for.
    ///
    /// Double support has a published figure, but it is about as wide as the
    /// whole population's spread (reliability ICC 0.53), so a "change" there
    /// would mostly be noise wearing a label. Steadiness keeps Apple's own
    /// OK / Low / Very Low and gets nothing of ours.
    static func makesCall(for metric: MobilityMetric) -> Bool {
        switch metric {
        case .walkingSpeed, .stepLength: true
        default: false
        }
    }

    /// Whether this metric gets a usual-versus-lately line at all.
    static func applies(to metric: MobilityMetric) -> Bool {
        metric != .steadiness
    }

    /// The baseline for `samples` as of `now`, or nil when either window has
    /// too few days to say anything.
    static func compute(metric: MobilityMetric,
                        samples: [MobilitySample],
                        now: Date = .now,
                        calendar: Calendar = .current) -> MobilityBaseline? {
        guard applies(to: metric) else { return nil }
        let today = calendar.startOfDay(for: now)

        func daysAgo(_ date: Date) -> Int? {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day
        }

        var recent: [Double] = []
        var usual: [Double] = []
        for sample in samples {
            guard let ago = daysAgo(sample.date), ago >= 0 else { continue }
            if ago < recentDays {
                recent.append(sample.value)
            } else if ago >= usualFrom, ago <= usualTo {
                usual.append(sample.value)
            }
        }

        guard recent.count >= minimumDays, usual.count >= minimumDays,
              let lately = median(recent), let usualValue = median(usual) else { return nil }

        let verdict: Verdict
        if makesCall(for: metric), let noise = metric.minimumDetectableChange {
            let difference = lately - usualValue
            if abs(difference) < noise {
                verdict = .withinUsual
            } else {
                verdict = difference > 0 ? .higher : .lower
            }
        } else {
            verdict = .noCall
        }
        return MobilityBaseline(metric: metric, usual: usualValue, lately: lately, verdict: verdict)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    // MARK: - Words

    /// Neutral direction words for this metric: faster/slower, longer/shorter.
    /// Never better or worse.
    var directionWord: String? {
        switch (metric, verdict) {
        case (.walkingSpeed, .higher), (.stairAscent, .higher), (.stairDescent, .higher): "faster"
        case (.walkingSpeed, .lower), (.stairAscent, .lower), (.stairDescent, .lower): "slower"
        case (.stepLength, .higher), (.sixMinuteWalk, .higher): "longer"
        case (.stepLength, .lower), (.sixMinuteWalk, .lower): "shorter"
        case (_, .higher): "higher"
        case (_, .lower): "lower"
        default: nil
        }
    }

    /// The sentence a card shows under its numbers.
    var sentence: String {
        switch verdict {
        case .higher, .lower:
            "Your last two weeks were \(directionWord ?? "different") than your usual, "
                + "by more than Health can measure reliably."
        case .withinUsual:
            "Within your usual range: the difference is smaller than Health can measure reliably."
        case .noCall where metric == .doubleSupport:
            "This measurement varies too much from day to day for Gait Pro to call a change."
        case .noCall:
            "Apple publishes no measurement-noise figure for this one, so Gait Pro does not call a change."
        }
    }
}
#endif
