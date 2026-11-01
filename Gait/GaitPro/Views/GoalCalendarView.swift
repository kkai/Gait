// Pro-only. Compiled out of the free app entirely. See the note at the top of
// `MobilityStore.swift` for why every file under GaitPro/ carries this guard.
#if GAITPRO
import SwiftUI

/// A month of goal days, and the streak they add up to.
///
/// Pro had a week and a year of charts, and nothing that asked you back
/// tomorrow. A streak does, as long as it is honest about what it counts: days
/// at or over the goal you have set *now*, since no earlier goal is stored.
/// The footnote says so.
struct GoalCalendarView: View {

    var totals: DailyTotals
    var goal: Int

    @State private var month = Calendar.current.startOfDay(for: .now)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let calendar = Calendar.current

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s4) {
            header
            streaks
            monthBar
            grid
            Text("Goal days count against your current goal of \(goal.formatted()) steps.")
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Header

    private var header: some View {
        Text("Goal days")
            .font(BrandType.sectionTitle)
            .foregroundStyle(.primary)
    }

    private var streaks: some View {
        let current = totals.currentStreak(goal: goal)
        let best = max(totals.bestStreak(goal: goal), current)
        return HStack(spacing: BrandMetrics.s3) {
            StreakFigure(value: current, label: "Current streak")
            StreakFigure(value: best, label: "Best")
        }
    }

    // MARK: - Month

    private var isCurrentMonth: Bool {
        calendar.isDate(month, equalTo: .now, toGranularity: .month)
    }

    /// The earliest month the totals reach back into.
    private var isFirstMonth: Bool {
        guard let first = calendar.date(byAdding: .day, value: -(HealthStore.goalDaysSpan - 1), to: .now) else {
            return true
        }
        return calendar.isDate(month, equalTo: first, toGranularity: .month) || month < first
    }

    private var monthBar: some View {
        HStack {
            Button {
                shiftMonth(by: -1)
            } label: {
                Label("Previous month", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .disabled(isFirstMonth)

            Spacer()

            VStack(spacing: 2) {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(BrandType.metricLabel.weight(.semibold))
                Text("\(totals.goalDays(inMonthOf: month, goal: goal)) goal days")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Spacer()

            Button {
                shiftMonth(by: 1)
            } label: {
                Label("Next month", systemImage: "chevron.right")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .disabled(isCurrentMonth)
        }
        .tint(BrandPalette.mark)
        .sensoryFeedback(.selection, trigger: month)
    }

    private func shiftMonth(by months: Int) {
        guard let next = calendar.date(byAdding: .month, value: months, to: month) else { return }
        withAnimation(BrandMotion.valueChange(reduceMotion: reduceMotion)) {
            month = next
        }
    }

    // MARK: - Grid

    /// The month's days, with leading blanks so the first lands under its
    /// weekday. Starts on the locale's first weekday, not always Sunday.
    private var cells: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let days = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        let dates = days.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: interval.start) }
        return Array(repeating: nil, count: leading) + dates.map(Optional.some)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: BrandMetrics.s1), count: 7)
        return LazyVGrid(columns: columns, spacing: BrandMetrics.s1) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                if let day {
                    DayCell(date: day, count: totals.count(on: day), goal: goal)
                } else {
                    Color.clear.frame(height: 1).accessibilityHidden(true)
                }
            }
        }
    }
}

/// One figure of the streak pair.
private struct StreakFigure: View {
    var value: Int
    var label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
            Text(value == 1 ? "1 day" : "\(value.formatted()) days")
                .font(BrandType.metricValue)
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BrandMetrics.s3)
        .brandCard(radius: BrandMetrics.radiusSmall)
        .accessibilityElement(children: .combine)
    }
}

/// A day: a tinted disc with a heavy periwinkle ring for a goal day, a thin
/// ring for a day with some steps, nothing for a day without. Today carries
/// an outline; future days are faint.
///
/// Heavy versus thin ring is a shape difference as well as a tonal one, so it
/// survives Differentiate Without Color, as the trail does. The number stays
/// in the primary text colour: white on periwinkle measures 4.26:1, under the
/// 4.5:1 a caption needs.
private struct DayCell: View {
    var date: Date
    var count: Int
    var goal: Int

    /// A fixed square that grows with Dynamic Type. Left to size itself, a
    /// cell without a ring had no width of its own and "10" truncated to "…".
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 32

    private var reached: Bool { count >= goal }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var isFuture: Bool { date > .now }

    var body: some View {
        ZStack {
            if reached {
                Circle().fill(BrandPalette.mark.opacity(0.22))
                Circle().strokeBorder(BrandPalette.mark, lineWidth: 3)
            } else if count > 0 {
                Circle().strokeBorder(BrandPalette.chartBarMuted, lineWidth: 1)
            }
            if isToday {
                Circle().strokeBorder(Color.primary, lineWidth: 1.5).padding(-3)
            }
            Text(date.formatted(.dateTime.day()))
                .font(BrandType.caption.monospacedDigit())
                .fontWeight(reached ? .semibold : .regular)
                .foregroundStyle(isFuture ? Color.secondary.opacity(0.5) : Color.primary)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(width: size, height: size)
        .padding(3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        if isFuture { return "" }
        let steps = "\(count.formatted()) steps"
        return reached ? "\(steps), goal reached" : steps
    }
}

#Preview {
    ScrollView {
        GoalCalendarView(totals: DailyTotals(PreviewData.history(days: 120).map { ($0.date, $0.count) }),
                         goal: 10_000)
            .padding()
    }
    .environment(\.brandVariant, .pro)
}
#endif
