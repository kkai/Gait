// Gait Pro only. The free widget extension compiles this folder too, and its
// app has no daily totals to draw a week or a streak from.
#if GAITPRO
import WidgetKit
import SwiftUI

/// The week strip from Pro's Today, beside today's count and the streak.
struct WeekWidget: Widget {
    let kind = "GaitWeek"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StepProvider()) { entry in
            WeekWidgetView(entry: entry)
                .containerBackground(BrandPalette.sky, for: .widget)
        }
        .configurationDisplayName("This Week")
        .description("Today's steps, the last seven days and your streak of goal days.")
        .supportedFamilies([.systemMedium])
    }
}

struct WeekWidgetView: View {
    var entry: StepEntry

    var body: some View {
        HStack(alignment: .top, spacing: BrandMetrics.s4) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today")
                    .font(BrandType.caption)
                    .foregroundStyle(BrandPalette.inkSecondary)
                Text(entry.steps.formatted())
                    .font(BrandType.hero(size: 30))
                    .foregroundStyle(BrandPalette.mark)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(entry.steps >= entry.goal ? "Goal reached" : "of \(entry.goal.formatted())")
                    .font(BrandType.caption)
                    .foregroundStyle(BrandPalette.inkSecondary)
                Spacer(minLength: 0)
                StreakLine(entry: entry)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            WeekStripView(days: entry.week, goal: entry.goal)
                .frame(maxWidth: .infinity)
        }
    }
}

/// How many goal days in a row, as a widget can honestly say it.
struct GoalStreakWidget: Widget {
    let kind = "GaitStreak"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StepProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Goal Streak")
        .description("How many days in a row you have reached your step goal.")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

struct StreakWidgetView: View {
    var entry: StepEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                Label(streakText, systemImage: "shoeprints.fill")
                    .font(.headline)
                    .widgetAccentable()
                Text("Best: \(days(entry.bestStreak))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .containerBackground(.clear, for: .widget)
        } else {
            small
                .containerBackground(BrandPalette.sky, for: .widget)
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s1) {
            Text("Goal streak")
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.inkSecondary)
            Text(entry.streak.formatted())
                .font(BrandType.hero(size: 44))
                .foregroundStyle(BrandPalette.mark)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .widgetAccentable()
            Text(entry.streak == 0 ? "Reach your goal to start one" : (entry.streak == 1 ? "day" : "days in a row"))
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.ink)
                .lineLimit(2)
            Spacer(minLength: 0)
            WeekDots(days: entry.week, goal: entry.goal)
            Text(entry.totalsAreStale ? "Open Gait Pro to update" : "Best: \(days(entry.bestStreak))")
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var streakText: String {
        entry.streak == 0 ? "No streak yet" : "\(dayCount(entry.streak)) streak"
    }
}

/// "5-day streak", or why the number may be behind.
private struct StreakLine: View {
    var entry: StepEntry

    var body: some View {
        Label {
            Text(entry.totalsAreStale
                 ? "Open Gait Pro to update"
                 : (entry.streak == 0 ? "No streak yet" : "\(dayCount(entry.streak)) streak"))
        } icon: {
            Image(systemName: "shoeprints.fill")
                .foregroundStyle(BrandPalette.mark)
        }
        .font(BrandType.caption)
        .foregroundStyle(BrandPalette.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

/// The last seven days as dots: filled for a goal day, ringed otherwise, the
/// same shape split as the goal calendar.
private struct WeekDots: View {
    var days: [(date: Date, count: Int)]
    var goal: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days, id: \.date) { day in
                Group {
                    if day.count >= goal {
                        Circle().fill(BrandPalette.mark)
                    } else {
                        Circle().strokeBorder(BrandPalette.chartBarMuted, lineWidth: 1.5)
                    }
                }
                .frame(width: 11, height: 11)
            }
        }
        .accessibilityHidden(true)
    }
}

/// "1-day", "5-day": the compound adjective in "5-day streak".
private func dayCount(_ days: Int) -> String {
    "\(days)-day"
}

/// "1 day", "5 days": a count on its own.
private func days(_ days: Int) -> String {
    days == 1 ? "1 day" : "\(days.formatted()) days"
}

#Preview(as: .systemMedium) {
    WeekWidget()
} timeline: {
    StepEntry.sample
}

#Preview(as: .systemSmall) {
    GoalStreakWidget()
} timeline: {
    StepEntry.sample
}
#endif
