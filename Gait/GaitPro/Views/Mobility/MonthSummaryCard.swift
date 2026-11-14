// Pro-only. Compiled out of the free app entirely; see `MobilityStore`.
#if GAITPRO
import SwiftUI

/// "November so far", against October: steps, goal days and walks from the
/// step totals and the walk log, then the walking measurements Health has
/// for both months.
///
/// The steps lines are counts the reader made, so they are stated plainly.
/// The measurement lines follow `MonthSummary`'s rule: a direction word only
/// for walking speed and step length past Apple's measurement noise, the
/// numbers alone for everything else.
struct MonthSummaryCard: View {

    var store: MobilityStore
    var totals: DailyTotals
    var goal: Int
    var walks: [WalkRecord]
    var now: Date = .now

    private var calendar: Calendar { .current }

    private var lastMonthDate: Date {
        calendar.date(byAdding: .month, value: -1, to: now) ?? now
    }

    private var thisMonthName: String { now.formatted(.dateTime.month(.wide)) }
    private var lastMonthName: String { lastMonthDate.formatted(.dateTime.month(.wide)) }

    private var stepsThisMonth: Int? { MonthSummary.averageSteps(totals.byDay, monthOf: now, now: now) }
    private var stepsLastMonth: Int? { MonthSummary.averageSteps(totals.byDay, monthOf: lastMonthDate, now: now) }

    private var walksThisMonth: Int {
        walks.filter { calendar.isDate($0.start, equalTo: now, toGranularity: .month) }.count
    }

    private var walksLastMonth: Int {
        walks.filter { calendar.isDate($0.start, equalTo: lastMonthDate, toGranularity: .month) }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(thisMonthName) so far")
                    .font(BrandType.sectionTitle)
                    .foregroundStyle(.primary)
                Text("Compared with \(lastMonthName)")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: BrandMetrics.s2) {
                if let steps = stepsThisMonth {
                    row(title: "Steps a day",
                        value: steps.formatted(),
                        last: stepsLastMonth.map { $0.formatted() })
                }
                if !totals.isEmpty {
                    row(title: "Goal days",
                        value: "\(totals.goalDays(inMonthOf: now, goal: goal))",
                        last: "\(totals.goalDays(inMonthOf: lastMonthDate, goal: goal))")
                }
                if walksThisMonth > 0 || walksLastMonth > 0 {
                    row(title: "Guided walks", value: "\(walksThisMonth)", last: "\(walksLastMonth)")
                }
            }

            if !store.monthComparisons.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: BrandMetrics.s2) {
                    ForEach(store.monthComparisons, id: \.metric) { comparison in
                        measurementRow(comparison)
                    }
                }
                Text("A direction is given only for walking speed and step length, and only when "
                     + "the change is larger than Health can measure reliably.")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if store.hasLoaded {
                Text("Walking measurements join this card once Health has five days of them this month.")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    /// "Steps a day   8,412   (October 7,950)".
    private func row(title: String, value: String, last: String?) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).foregroundStyle(.secondary)
                Spacer(minLength: BrandMetrics.s2)
                Text(value).fontWeight(.semibold).foregroundStyle(.primary)
                if let last {
                    Text("\(lastMonthName) \(last)").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.secondary)
                Text(last.map { "\(value) · \(lastMonthName) \($0)" } ?? value)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
            }
        }
        .font(BrandType.metricLabel.monospacedDigit())
        .accessibilityElement(children: .combine)
    }

    private func measurementRow(_ comparison: MonthSummary.Comparison) -> some View {
        let baseline = comparison.baseline
        let called = baseline.verdict == .higher || baseline.verdict == .lower
        return HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s2) {
            Image(systemName: called
                  ? (baseline.verdict == .higher ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                  : comparison.metric.symbol)
                .foregroundStyle(called ? BrandPalette.mark : .secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(comparison.metric.title)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(measurementLine(comparison))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(BrandType.metricLabel.monospacedDigit())
        .accessibilityElement(children: .combine)
    }

    private func measurementLine(_ comparison: MonthSummary.Comparison) -> String {
        let metric = comparison.metric
        let now = metric.format(comparison.thisMonth)
        guard let last = comparison.lastMonth else {
            return "\(now) so far · no \(lastMonthName) measurements"
        }
        let numbers = "\(now) · \(lastMonthName) \(metric.format(last))"
        switch comparison.baseline.verdict {
        case .higher, .lower:
            return "\(numbers) · \(comparison.baseline.directionWord ?? "different")"
        case .withinUsual:
            return "\(numbers) · about the same"
        case .noCall:
            return numbers
        }
    }
}
#endif
