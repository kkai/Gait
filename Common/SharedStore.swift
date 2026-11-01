import Foundation

/// The App Group each app shares with its widgets, and what goes through it.
///
/// A widget runs in its own process and cannot see the app's
/// `UserDefaults.standard`, so the goal and the last counts the app saw live
/// in the group's suite instead. Each app has its own group: Gait and Gait Pro
/// never read each other's numbers.
///
/// Only derived numbers go in here: today's count, the goal, and for Pro one
/// total per day. No mobility measurement is ever written, and the suite is
/// local to the device (no iCloud), which is what 5.1.3(ii) asks of health data.
nonisolated enum SharedStore {

    static var groupIdentifier: String {
        #if GAITPRO
        "group.de.kaikunze.GaitPro"
        #else
        "group.de.kaikunze.Gait"
        #endif
    }

    /// The group suite, or `.standard` if the entitlement is missing (a
    /// misconfigured build still runs; its widgets just stay at the placeholder).
    nonisolated(unsafe) static let defaults: UserDefaults =
        UserDefaults(suiteName: groupIdentifier) ?? .standard

    private static let migratedKey = "migratedGoalFromStandardDefaults"
    private static let todayCountKey = "todayCount"
    private static let todayDateKey = "todayCountDate"
    private static let dailyTotalsKey = "dailyTotals"
    private static let dailyTotalsDateKey = "dailyTotalsDate"

    /// Copies the goal 3.1 kept in `.standard` into the group, once. Only the
    /// app calls this: a widget's `.standard` is its own and empty, and running
    /// it there would mark the move done with nothing moved.
    static func migrateGoal(from old: UserDefaults = .standard) {
        guard !defaults.bool(forKey: migratedKey) else { return }
        if defaults.object(forKey: GoalDefaults.key) == nil,
           let goal = old.object(forKey: GoalDefaults.key) {
            defaults.set(goal, forKey: GoalDefaults.key)
        }
        defaults.set(true, forKey: migratedKey)
    }

    static var goal: Int {
        let stored = defaults.integer(forKey: GoalDefaults.key)
        return stored > 0 ? stored : GoalDefaults.defaultGoal
    }

    // MARK: - Today

    /// The last count the app saw, and when. A count from an earlier day is
    /// worth nothing today, so the reader gets nil rather than yesterday's total.
    static func todayCount(on date: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let saved = defaults.object(forKey: todayDateKey) as? Date,
              calendar.isDate(saved, inSameDayAs: date) else { return nil }
        return defaults.integer(forKey: todayCountKey)
    }

    static func saveToday(_ count: Int, at date: Date = .now) {
        defaults.set(count, forKey: todayCountKey)
        defaults.set(date, forKey: todayDateKey)
    }

    // MARK: - Daily totals (Gait Pro)

    /// One total per day, keyed by the day's start. Pro writes it from Health
    /// after each history read; the week and streak widgets read it.
    static func dailyTotals() -> DailyTotals {
        guard let data = defaults.data(forKey: dailyTotalsKey),
              let decoded = try? JSONDecoder().decode([Date: Int].self, from: data) else {
            return DailyTotals()
        }
        return DailyTotals(decoded)
    }

    static func saveDailyTotals(_ totals: DailyTotals, at date: Date = .now) {
        guard let data = try? JSONEncoder().encode(totals.byDay) else { return }
        defaults.set(data, forKey: dailyTotalsKey)
        defaults.set(date, forKey: dailyTotalsDateKey)
    }

    /// When Pro last wrote the totals. Past days only change when the app
    /// reads Health, so a widget says how old they are once that is not today.
    static var dailyTotalsUpdated: Date? {
        defaults.object(forKey: dailyTotalsDateKey) as? Date
    }
}

extension UserDefaults {
    /// Where the goal lives, so the widgets can read it. Pass it as
    /// `@AppStorage(GoalDefaults.key, store: .gaitShared)`.
    nonisolated(unsafe) static let gaitShared = SharedStore.defaults
}
