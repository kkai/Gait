import Foundation

/// Synthetic step data for previews and screenshot runs.
///
/// This exists because **the simulator has no pedometer**. `CMPedometer`'s
/// availability checks all return false there, so `CoreMotionStore` bails out
/// and the free app renders its "No data available" sentence and nothing else.
/// Every screenshot of the hero screen would otherwise be a screenshot of an
/// empty state.
///
/// The numbers are invented and deterministic, which is both what makes
/// screenshots reproducible and what `AGENTS.md` requires: *"Never commit real
/// step data — use anonymized fixtures for demos and screenshots."*
///
/// Enabled by the `-GaitUIPreviewData` launch argument, and compiled out of
/// release builds entirely.
enum PreviewData {

    /// Whether the stores should serve fixtures instead of live sensors.
    static var isEnabled: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-GaitUIPreviewData")
        #else
        return false
        #endif
    }

    /// Which screenshot scene to stage, from `-GaitUIScene`.
    ///
    /// Store screenshots need states the app cannot be launched into: a
    /// finished day, the tip jar sheet open, and (`almost`) a day that crosses
    /// its goal a few seconds after launch. Driving those with synthetic
    /// taps is fragile, so they are named instead.
    static var scene: String? {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-GaitUIPreviewData")
            ? UserDefaults.standard.string(forKey: "GaitUIScene")
            : nil
        #else
        return nil
        #endif
    }

    /// The day the fixtures describe, honouring the requested scene.
    static var today: CurrentStep {
        switch scene {
        case "complete": completedDay
        case "almost": almostThere
        default: dayInProgress
        }
    }

    /// Serves the scene to a store, once per launch.
    ///
    /// Once, because the stores are asked to start again on every return to
    /// the foreground and on pull to refresh, and the `almost` scene would
    /// otherwise step back under its goal each time and cross it again.
    static func stage(into apply: @escaping (CurrentStep) -> Void) {
        guard !staged else { return }
        staged = true
        apply(today)

        guard scene == "almost" else { return }
        Task {
            // Long enough for the walk-in to finish first, so a recording shows
            // the two moments one after the other rather than on top of each other.
            try? await Task.sleep(for: .seconds(3.5))
            apply(goalJustCrossed)
        }
    }

    private static var staged = false

    /// A day in progress: far enough along to show a partly walked trail, not
    /// so far that the goal-reached state hides the unearned prints.
    static let dayInProgress = CurrentStep(count: 7_412,
                                   date: Date(),
                                   distance: 5_890,
                                   pace: 0.76,
                                   floorUp: 6,
                                   floorDown: 4,
                                   cadence: 1.81)

    /// A day already finished, for capturing the goal-reached state.
    static let completedDay = CurrentStep(count: 11_260,
                                          date: Date(),
                                          distance: 8_940,
                                          pace: 0.74,
                                          floorUp: 9,
                                          floorDown: 8,
                                          cadence: 1.86)

    /// A few hundred steps short, then over: the only way to watch the goal
    /// being reached on a simulator, which cannot take a step.
    static let almostThere = CurrentStep(count: 9_720,
                                         date: Date(),
                                         distance: 7_720,
                                         pace: 0.75,
                                         floorUp: 8,
                                         floorDown: 7,
                                         cadence: 1.84)

    static let goalJustCrossed = CurrentStep(count: 10_036,
                                             date: Date(),
                                             distance: 7_970,
                                             pace: 0.75,
                                             floorUp: 8,
                                             floorDown: 7,
                                             cadence: 1.84)

    /// Yesterday up to this time of day, so the comparison under the hero
    /// has a number: today's 7,412 in progress is 1,240 ahead of it, the
    /// finished day 1,410 ahead.
    static var yesterdaySoFar: Int {
        switch scene {
        case "complete": 9_850
        default: 6_172
        }
    }

    /// Brisk minutes today, in proportion to the scene's count.
    static var briskMinutes: Int {
        switch scene {
        case "complete": 41
        case "almost": 34
        default: 23
        }
    }

    /// Recent days, oldest first, ending today.
    ///
    /// The last seven are hand-picked so the chart has a shape worth looking at:
    /// two days under goal and a weekend bump. Anything before that is
    /// generated from a fixed pattern rather than randomly, so a 90-day chart
    /// looks the same on every run and screenshots stay comparable.
    static func history(days: Int = 7, goal: Int = GoalDefaults.defaultGoal) -> [Step] {
        let recent = [8_140, 11_020, 6_480, 12_310, 9_870, 13_450, dayInProgress.count]
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())

        return (0..<days).compactMap { index in
            let offset = index - (days - 1)          // negative, 0 is today
            guard let date = calendar.date(byAdding: .day, value: offset, to: startOfToday)
            else { return nil }

            let fromEnd = -offset                    // 0 today, 1 yesterday...
            let count: Int
            if fromEnd < recent.count {
                count = recent[recent.count - 1 - fromEnd]
            } else {
                let wave = sin(Double(fromEnd) / 5.5) * 2_400 + sin(Double(fromEnd) / 17) * 1_500
                count = max(1_200, Int(9_600 + wave))
            }
            return Step(count: count, date: date)
        }
    }
}
