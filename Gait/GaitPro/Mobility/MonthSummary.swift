// Pro-only. Compiled out of the free app entirely; see `MobilityStore`.
#if GAITPRO
import Foundation

/// This month so far against last month, for the summary card.
///
/// Calendar months, because that is how people think about "how was
/// November", and medians, for the same reason `MobilityBaseline` uses them.
/// A change is called by the same rule: walking speed and step length only,
/// and only when the difference reaches Apple's minimum detectable change.
/// The comparison reuses `MobilityBaseline` so the words stay identical:
/// `usual` is last month, `lately` is this month so far.
///
/// Pure Foundation, checked by `tools/verify_baseline`.
nonisolated enum MonthSummary {

    /// Days with a value each month needs before it is compared.
    static let minimumDays = 5

    /// The first instant of this month and of last month.
    static func months(around now: Date, calendar: Calendar = .current) -> (this: Date, last: Date)? {
        guard let this = calendar.dateInterval(of: .month, for: now)?.start,
              let last = calendar.date(byAdding: .month, value: -1, to: this) else { return nil }
        return (this, last)
    }

    /// This month's median against last month's, or nil when this month has
    /// too few days yet. Last month missing still yields a comparison with a
    /// `.noCall` verdict and `usual` equal to this month, so the card can show
    /// this month's level alone; check `hasLastMonth`.
    static func compare(metric: MobilityMetric,
                        samples: [MobilitySample],
                        now: Date = .now,
                        calendar: Calendar = .current) -> Comparison? {
        guard MobilityBaseline.applies(to: metric),
              let months = months(around: now, calendar: calendar) else { return nil }

        let thisValues = samples.filter { $0.date >= months.this && $0.date <= now }.map(\.value)
        let lastValues = samples.filter { $0.date >= months.last && $0.date < months.this }.map(\.value)

        guard thisValues.count >= minimumDays, let thisMedian = MobilityBaseline.median(thisValues) else {
            return nil
        }
        guard lastValues.count >= minimumDays, let lastMedian = MobilityBaseline.median(lastValues) else {
            return Comparison(baseline: MobilityBaseline(metric: metric, usual: thisMedian,
                                                         lately: thisMedian, verdict: .noCall),
                              hasLastMonth: false)
        }

        let verdict: MobilityBaseline.Verdict
        if MobilityBaseline.makesCall(for: metric), let noise = metric.minimumDetectableChange {
            let difference = thisMedian - lastMedian
            verdict = abs(difference) < noise ? .withinUsual : (difference > 0 ? .higher : .lower)
        } else {
            verdict = .noCall
        }
        return Comparison(baseline: MobilityBaseline(metric: metric, usual: lastMedian,
                                                     lately: thisMedian, verdict: verdict),
                          hasLastMonth: true)
    }

    nonisolated struct Comparison: Equatable, Sendable {
        /// `usual` = last month, `lately` = this month so far.
        let baseline: MobilityBaseline
        let hasLastMonth: Bool

        var metric: MobilityMetric { baseline.metric }
        var thisMonth: Double { baseline.lately }
        var lastMonth: Double? { hasLastMonth ? baseline.usual : nil }
    }

    // MARK: - Steps

    /// Average steps a day over the month of `month`, counting finished days
    /// only: today is still being walked, and a half day would drag the
    /// average down every morning. Nil when there is no finished day.
    static func averageSteps(_ byDay: [Date: Int],
                             monthOf month: Date,
                             now: Date = .now,
                             calendar: Calendar = .current) -> Int? {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return nil }
        let today = calendar.startOfDay(for: now)
        let counts = byDay.filter { day, _ in
            day >= interval.start && day < interval.end && day < today
        }.map(\.value)
        guard !counts.isEmpty else { return nil }
        return Int((Double(counts.reduce(0, +)) / Double(counts.count)).rounded())
    }
}
#endif
