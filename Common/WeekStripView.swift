import SwiftUI

/// Seven capsules, one per day, height proportional to steps. Pro's Today card
/// and its week widget draw the same strip.
///
/// Takes zero-filled days (`DailyTotals.days(7)`): a day without steps is a
/// short capsule, not a missing one.
struct WeekStripView: View {
    var days: [(date: Date, count: Int)]
    var goal: Int

    private var peak: Int {
        max(goal, days.map(\.count).max() ?? goal)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: BrandMetrics.s2) {
            ForEach(days, id: \.date) { day in
                VStack(spacing: BrandMetrics.s1) {
                    GeometryReader { proxy in
                        let fraction = peak > 0 ? Double(day.count) / Double(peak) : 0
                        VStack {
                            Spacer(minLength: 0)
                            Capsule()
                                .fill(day.count >= goal
                                      ? BrandPalette.chartBar
                                      : BrandPalette.chartBarMuted)
                                .frame(height: max(4, proxy.size.height * fraction))
                                // Full column width made a short day a round blob.
                                .frame(maxWidth: 22)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(BrandType.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue(day.count >= goal
                                    ? "\(day.count.formatted()) steps, goal reached"
                                    : "\(day.count.formatted()) steps")
            }
        }
    }
}
