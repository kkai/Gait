import Foundation

/// Steps per calendar day, and what can be read off them: the week, goal days
/// and streaks.
///
/// Pure Foundation, so `tools/verify_streak` can check it with bare `swiftc`
/// the way `verify_trail` checks the trail geometry.
nonisolated struct DailyTotals: Equatable, Sendable {

    /// Keyed by the start of each day in the calendar the totals were read in.
    private(set) var byDay: [Date: Int]

    init(_ byDay: [Date: Int] = [:]) {
        self.byDay = byDay
    }

    /// Builds from rows, as `HealthStore` loads them (one per day with steps).
    init(_ steps: [(date: Date, count: Int)], calendar: Calendar = .current) {
        var byDay: [Date: Int] = [:]
        for step in steps {
            byDay[calendar.startOfDay(for: step.date), default: 0] += step.count
        }
        self.byDay = byDay
    }

    var isEmpty: Bool { byDay.isEmpty }

    func count(on day: Date, calendar: Calendar = .current) -> Int {
        byDay[calendar.startOfDay(for: day)] ?? 0
    }

    /// Raises one day's total, never lowers it. Today's Health total lags the
    /// pedometer (and the pedometer misses Watch-only steps), so a day takes
    /// whichever source has seen more.
    mutating func raise(_ day: Date, to count: Int, calendar: Calendar = .current) {
        let key = calendar.startOfDay(for: day)
        byDay[key] = max(byDay[key] ?? 0, count)
    }

    /// Drops days older than `days` before `today`, so the stored copy stays small.
    func trimmed(keepingDays days: Int, before today: Date = .now, calendar: Calendar = .current) -> DailyTotals {
        guard let cutoff = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: today)) else {
            return self
        }
        return DailyTotals(byDay.filter { $0.key >= cutoff })
    }

    /// The last `days` days ending on `today`, oldest first, with a zero for
    /// every day nothing was recorded. A day with no steps is still a day: the
    /// week strip used to close up around it, so six bars could read as a week.
    func days(_ days: Int, endingOn today: Date = .now, calendar: Calendar = .current) -> [(date: Date, count: Int)] {
        let end = calendar.startOfDay(for: today)
        return (0..<days).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: end).map { ($0, count(on: $0, calendar: calendar)) }
        }
    }

    // MARK: - Streaks

    /// Consecutive goal days up to today.
    ///
    /// Today counts once its goal is reached, and does not break the streak
    /// while it is still being walked: at 9 a.m. a five-day streak is still
    /// five, not zero.
    func currentStreak(goal: Int, today: Date = .now, calendar: Calendar = .current) -> Int {
        guard goal > 0 else { return 0 }
        var day = calendar.startOfDay(for: today)
        if count(on: day, calendar: calendar) < goal {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while count(on: day, calendar: calendar) >= goal {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// The longest run of consecutive goal days anywhere in the totals.
    func bestStreak(goal: Int, calendar: Calendar = .current) -> Int {
        guard goal > 0 else { return 0 }
        let goalDays = byDay.filter { $0.value >= goal }.keys.sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in goalDays {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }

    /// How many days in the month containing `month` reached the goal.
    func goalDays(inMonthOf month: Date, goal: Int, calendar: Calendar = .current) -> Int {
        guard goal > 0, let interval = calendar.dateInterval(of: .month, for: month) else { return 0 }
        // Not `interval.contains`: it includes the end, which is the first
        // midnight of the next month.
        return byDay.filter { $0.key >= interval.start && $0.key < interval.end && $0.value >= goal }.count
    }
}
