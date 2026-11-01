import Foundation
import CoreMotion
import OSLog
import Observation

/// What the motion coprocessor remembers, for the free app: about seven days
/// of steps, kept by the iPhone itself whether or not Gait was open.
///
/// `CoreMotionStore` follows today live. This asks the pedometer about the
/// past instead, with one-off queries: yesterday up to this time of day, each
/// of the last seven days, and today minute by minute for brisk minutes. All
/// of it stays on the device, the same as the count, and none of it needs
/// Health.
@Observable
final class MotionHistory {

    /// Steps yesterday from midnight to this time of day. Nil until read, and
    /// wherever the pedometer cannot be asked.
    private(set) var yesterdaySoFar: Int?

    /// The six days before today, start of day to count. Today's bar comes
    /// from the live count instead, so it moves with the hero.
    private(set) var pastDays = DailyTotals()

    /// Minutes today with at least `briskCadence` steps in them.
    private(set) var briskMinutes: Int?

    /// 100 steps a minute: the pace most walkers reach only when they mean to
    /// get somewhere. Gait reports the minutes and claims nothing about them.
    static let briskCadence = 100

    private let pedometer = CMPedometer()

    /// Brisk minutes per finished hour of today. A finished hour cannot change,
    /// so each one is asked about once; only the current hour is asked again.
    private var briskByHour: [Date: Int] = [:]
    private var pastDaysRead: Date?
    private var lastRefresh: Date?
    private var isRefreshing = false

    /// Reads whatever is out of date. Cheap to call on every count update: it
    /// asks the pedometer at most once a minute, and the past days once a day.
    func refresh(now: Date = .now, force: Bool = false) async {
        if PreviewData.isEnabled {
            stagePreview(now: now)
            return
        }
        guard CMPedometer.isStepCountingAvailable(),
              CMPedometer.authorizationStatus() == .authorized,
              !isRefreshing else { return }
        if !force, let lastRefresh, now.timeIntervalSince(lastRefresh) < 60,
           Calendar.current.isDate(lastRefresh, inSameDayAs: now) { return }

        isRefreshing = true
        defer { isRefreshing = false }
        lastRefresh = now

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

        // Yesterday "at this time" is the same wall-clock time, which on the
        // day after a clock change is not exactly 24 hours ago.
        if let sameTime = calendar.date(byAdding: .day, value: -1, to: now),
           let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            yesterdaySoFar = await Self.steps(pedometer, from: yesterday, to: sameTime)
        }

        if pastDaysRead.map({ !calendar.isDate($0, inSameDayAs: now) }) ?? true {
            var byDay: [Date: Int] = [:]
            for offset in 1...6 {
                guard let start = calendar.date(byAdding: .day, value: -offset, to: today),
                      let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
                byDay[start] = await Self.steps(pedometer, from: start, to: end) ?? 0
            }
            pastDays = DailyTotals(byDay)
            pastDaysRead = now
        }

        briskMinutes = await briskMinutes(today: today, now: now)
    }

    /// Asks hour by hour first: an hour with fewer than 100 steps cannot hold
    /// a brisk minute, so only the hours that could are asked minute by minute.
    /// A typical day is a few hundred queries the first time and a few dozen
    /// after that.
    private func briskMinutes(today: Date, now: Date) async -> Int? {
        let calendar = Calendar.current
        briskByHour = briskByHour.filter { calendar.isDate($0.key, inSameDayAs: today) }

        var total = 0
        var hour = today
        while hour < now {
            guard let nextHour = calendar.date(byAdding: .hour, value: 1, to: hour) else { break }
            let finished = nextHour <= now
            if finished, let known = briskByHour[hour] {
                total += known
            } else {
                let end = min(nextHour, now)
                guard let hourSteps = await Self.steps(pedometer, from: hour, to: end) else { return nil }
                var minutes = 0
                if hourSteps >= Self.briskCadence {
                    var minute = hour
                    // Whole minutes only: the one in progress is counted once it ends.
                    while minute.addingTimeInterval(60) <= end {
                        let next = minute.addingTimeInterval(60)
                        if let count = await Self.steps(pedometer, from: minute, to: next),
                           count >= Self.briskCadence {
                            minutes += 1
                        }
                        minute = next
                    }
                }
                if finished { briskByHour[hour] = minutes }
                total += minutes
            }
            hour = nextHour
        }
        return total
    }

    /// One query. The pedometer answers on its own queue; holding `pedometer`
    /// in the handler keeps it alive until it does.
    private nonisolated static func steps(_ pedometer: CMPedometer, from start: Date, to end: Date) async -> Int? {
        guard start < end else { return 0 }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, error in
                _ = pedometer
                if let error {
                    motionLog.error("history query failed: \(error.localizedDescription, privacy: .public)")
                }
                continuation.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }

    private func stagePreview(now: Date) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        yesterdaySoFar = PreviewData.yesterdaySoFar
        pastDays = DailyTotals(PreviewData.history(days: 7)
            .filter { $0.date < today }
            .map { (date: $0.date, count: $0.count) })
        briskMinutes = PreviewData.briskMinutes
    }
}
