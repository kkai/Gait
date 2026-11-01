import WidgetKit
import CoreMotion
import Foundation

/// One moment of a widget: today's count against the goal, and for Gait Pro
/// the days behind it.
struct StepEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
    /// Gait Pro's daily totals, today raised to `steps`. Empty in Gait.
    let totals: DailyTotals
    /// When Pro last wrote `totals`. Past days only change when the app
    /// reads Health, so the week and streak widgets say how old they are.
    let totalsUpdated: Date?

    var progress: Double { goal > 0 ? Double(steps) / Double(goal) : 0 }
    var streak: Int { totals.currentStreak(goal: goal, today: date) }
    var bestStreak: Int { max(totals.bestStreak(goal: goal), streak) }
    var week: [(date: Date, count: Int)] { totals.days(7, endingOn: date) }

    /// Past days not read since before yesterday: the streak may be missing days.
    var totalsAreStale: Bool {
        guard let totalsUpdated,
              let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: date))
        else { return !totals.isEmpty }
        return totalsUpdated < yesterday
    }

    /// For the widget gallery and the placeholder: a day in progress, and a
    /// recent run of goal days so the streak widget has something to show.
    /// Invented numbers, like the app's `PreviewData`.
    static var sample: StepEntry {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let recent = [6_480, 12_310, 10_870, 13_450, 11_020, 10_140, 7_412]
        var byDay: [Date: Int] = [:]
        for (index, count) in recent.enumerated() {
            if let day = calendar.date(byAdding: .day, value: index - (recent.count - 1), to: today) {
                byDay[day] = count
            }
        }
        return StepEntry(date: .now, steps: 7_412, goal: GoalDefaults.defaultGoal,
                         totals: DailyTotals(byDay), totalsUpdated: .now)
    }
}

/// Reads the newest count it can get: its own pedometer query where the
/// system allows one, else what the app last saw today.
///
/// A widget cannot keep a pedometer session running, so between refreshes it
/// is a snapshot. It asks again every fifteen minutes and at midnight; the
/// app also asks it to reload as the count changes.
struct StepProvider: TimelineProvider {

    func placeholder(in context: Context) -> StepEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (StepEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        Task { completion(await Self.entry(at: .now)) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StepEntry>) -> Void) {
        Task {
            let now = Date.now
            let entry = await Self.entry(at: now)
            let calendar = Calendar.current
            let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
            let next = min(now.addingTimeInterval(15 * 60), midnight)

            var entries = [entry]
            // A new day starts at zero, whether or not WidgetKit wakes the
            // provider on the dot.
            if midnight <= next {
                var totals = entry.totals
                totals.raise(midnight, to: 0)
                entries.append(StepEntry(date: midnight, steps: 0, goal: entry.goal,
                                         totals: totals, totalsUpdated: entry.totalsUpdated))
            }
            completion(Timeline(entries: entries, policy: .after(next.addingTimeInterval(60))))
        }
    }

    static func entry(at date: Date) async -> StepEntry {
        let saved = SharedStore.todayCount(on: date) ?? 0
        let measured = await todaySteps(until: date) ?? 0
        let steps = max(saved, measured)
        var totals = SharedStore.dailyTotals()
        if !totals.isEmpty { totals.raise(date, to: steps) }
        return StepEntry(date: date, steps: steps, goal: SharedStore.goal,
                         totals: totals, totalsUpdated: SharedStore.dailyTotalsUpdated)
    }

    /// Today's steps from the motion coprocessor, or nil where the widget may
    /// not ask (no pedometer, Motion not allowed). Never prompts: a widget
    /// cannot show a permission sheet.
    private static func todaySteps(until date: Date) async -> Int? {
        guard CMPedometer.isStepCountingAvailable(),
              CMPedometer.authorizationStatus() == .authorized else { return nil }
        let pedometer = CMPedometer()
        let start = Calendar.current.startOfDay(for: date)
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: date) { data, _ in
                // Holding `pedometer` here keeps it alive until it answers.
                _ = pedometer
                continuation.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }
}
