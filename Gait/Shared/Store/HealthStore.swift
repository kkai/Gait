// Pro-only. Compiled out of the free app entirely.
//
// Both targets synchronize this one source folder, so without this guard
// `HealthStore` and the whole GaitPro tree land in the free binary too. That is
// not merely dead weight: the free app then *links HealthKit and references its
// symbols* while having no HealthKit entitlement and no health purpose strings,
// and App Store Connect rejects the upload during processing with ITMS-90683.
// `altool --validate-app` does not catch it, so it costs a full upload round
// trip to discover.
//
// Excluding it here also makes ROADMAP.md's paywall thesis literally true: the
// free binary cannot read Health because the code is not in it.
#if GAITPRO
//
//  HealthStore.swift
//  Gait
//
//

import Foundation
import OSLog
import HealthKit
import CoreMotion
import Observation

enum HealthError: Error {
    case healthDataNotAvailable
    case pedometerNotAvailable
}

@Observable
class HealthStore {

    var steps: [Step] = []
    /// The range `steps` was last loaded for.
    private(set) var loadedDays = 7
    /// False until the first history read has finished, so an empty `steps`
    /// is not mistaken for "no data" while it is still loading.
    private(set) var hasLoadedSteps = false
    var currentStep: CurrentStep = CurrentStep(count: 0, date: Date(), distance: 0.0, pace: 0.0, floorUp: 0.0, floorDown: 0.0, cadence: 0.0)
    var healthStore: HKHealthStore?
    var lastError: Error?
    /// Whether Health exists here and whether its sheet has been answered.
    /// See `HealthAccess` for why "refused" is not one of the answers.
    private(set) var access: HealthAccess = .asked
    /// Bumped on every reread of `access`, so a screen can reload on the
    /// answer arriving even when the value itself did not change.
    private(set) var accessChecks = 0
    /// Health's total for each of the last `goalDaysSpan` days, for goal days,
    /// streaks and the widgets. Today is raised to the pedometer's count when
    /// that is higher, since Health records with a lag.
    private(set) var dailyTotals = DailyTotals()
    /// About a year, plus a margin so a streak that started last November
    /// still has its first day.
    static let goalDaysSpan = 400
    /// Today's hero counts with the pedometer, not with Health, so it has its
    /// own reasons to be empty.
    var motionAvailability: CoreMotionStore.Availability { CoreMotionStore.currentAvailability }

    private let pedometer = CMPedometer()

    /// See the note in `CoreMotionStore`: the old gate asked about pause/resume
    /// events rather than step counting, and refused to count at all on a device
    /// missing either capability.
    private var isPedometerAvailable: Bool {
        CMPedometer.isStepCountingAvailable()
    }

    init() {
        if HKHealthStore.isHealthDataAvailable() {
            healthStore = HKHealthStore()
        } else {
            lastError = HealthError.healthDataNotAvailable
            access = .unavailable
        }
    }

    /// Rereads `access`. Cheap, and worth doing on every return to the
    /// foreground, since the answer can change in Settings or Health meanwhile.
    func refreshAccess() async {
        defer { accessChecks += 1 }
        if PreviewData.isEnabled {
            access = .asked
            return
        }
        access = await HealthAccess.current(healthStore)
    }

    func initializePodometer() {
        if PreviewData.isEnabled {
            PreviewData.stage { [weak self] step in self?.apply(step) }
            return
        }

        guard isPedometerAvailable else {
            motionLog.notice("pedometer unavailable on this device")
            lastError = HealthError.pedometerNotAvailable
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())

        motionLog.debug("starting pedometer updates")

        pedometer.startUpdates(from: startOfDay) { [weak self] (data, error) in
            if let error = error {
                motionLog.error("pedometer failed: \(error.localizedDescription, privacy: .public)")
                DispatchQueue.main.async {
                    self?.lastError = error
                }
                return
            }

            guard let data = data else {
                motionLog.debug("pedometer callback with no data")
                return
            }

            motionLog.debug("pedometer update received")

            let step = CurrentStep(
                count: data.numberOfSteps.intValue,
                date: Date(),
                distance: data.distance?.doubleValue ?? 0.0,
                pace: data.currentPace?.doubleValue ?? 0.0,
                floorUp: data.floorsAscended?.doubleValue ?? 0.0,
                floorDown: data.floorsDescended?.doubleValue ?? 0.0,
                cadence: data.currentCadence?.doubleValue ?? 0.0
            )

            DispatchQueue.main.async {
                self?.apply(step)
            }
        }
    }

    /// One place for a new count to land, so the goal days and the widgets
    /// see every reading the hero does.
    private func apply(_ step: CurrentStep) {
        currentStep = step
        dailyTotals.raise(step.date, to: step.count)
        WidgetBridge.publishToday(step.count)
    }

    func stopPedometerUpdates() {
        pedometer.stopUpdates()
        motionLog.debug("pedometer updates stopped")
    }

    deinit {
        stopPedometerUpdates()
    }
    
    /// Restarts today's count and rereads the history behind it. For pull to
    /// refresh and for coming back to the foreground.
    ///
    /// Rereads whatever range is loaded rather than the default week, because
    /// `steps` is shared with History and shrinking it here would cut the
    /// chart back to seven days under a picker still saying 1Y.
    func refreshToday() async {
        initializePodometer()
        await refreshAccess()
        try? await calculateSteps(days: loadedDays)
        await loadGoalDays()
    }

    /// Reads a year of daily totals for the goal calendar, the streak and the
    /// widgets, then hands them to the widgets.
    ///
    /// Kept apart from `steps`, which History resizes with its range picker:
    /// the calendar must not shrink to a week because History was last on 1W.
    func loadGoalDays() async {
        let days = Self.goalDaysSpan
        var totals: DailyTotals
        if PreviewData.isEnabled {
            totals = DailyTotals(PreviewData.history(days: days).map { ($0.date, $0.count) })
        } else {
            guard let healthStore,
                  let rows = try? await Self.dailySteps(days: days, from: healthStore) else { return }
            totals = DailyTotals(rows)
        }
        totals.raise(currentStep.date, to: currentStep.count)
        dailyTotals = totals
        WidgetBridge.publishTotals(totals)
    }

    /// Health's step total per local day for the last `days` days, oldest
    /// first, skipping days without steps.
    private static func dailySteps(days: Int, from healthStore: HKHealthStore) async throws -> [(date: Date, count: Int)] {
        let calendar = Calendar.current
        let endDate = Date()
        let startOfToday = calendar.startOfDay(for: endDate)
        guard let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: startOfToday) else { return [] }
        let predicate = HKSamplePredicate.quantitySample(
            type: HKQuantityType(.stepCount),
            predicate: HKQuery.predicateForSamples(withStart: startDate, end: endDate))
        let query = HKStatisticsCollectionQueryDescriptor(predicate: predicate, options: .cumulativeSum,
                                                          anchorDate: startOfToday,
                                                          intervalComponents: DateComponents(day: 1))
        let collection = try await query.result(for: healthStore)
        var rows: [(date: Date, count: Int)] = []
        collection.enumerateStatistics(from: startDate, to: endDate) { statistics, _ in
            let count = Int(statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0)
            if count > 0 { rows.append((statistics.startDate, count)) }
        }
        return rows
    }

    /// - Parameter days: how far back to read. The History screen's range
    ///   picker drives this; it used to be hardcoded to 7, so the picker
    ///   changed the highlighted segment and nothing else.
    func calculateSteps(days: Int = 7) async throws {
        loadedDays = days
        defer { hasLoadedSteps = true }

        // Neither a pedometer nor Health samples exist on the simulator, so a
        // screenshot or preview run serves fixtures instead. See `PreviewData`.
        if PreviewData.isEnabled {
            PreviewData.stage { [weak self] step in self?.apply(step) }
            steps = PreviewData.history(days: days)
            return
        }

        guard let healthStore = self.healthStore else { return }

        // Buckets are anchored to local midnight. They used to be anchored to
        // the moment of the query, so each "day" ran from, say, 14:32 to 14:32
        // and no row matched the total the Health app shows for that date.
        let calendar = Calendar.current
        let endDate = Date()
        let startOfToday = calendar.startOfDay(for: endDate)
        let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: startOfToday)
        
        let stepType = HKQuantityType(.stepCount)
        let everyDay = DateComponents(day:1)
        let thisWeek = HKQuery.predicateForSamples(withStart: startDate, end: endDate)
        let stepsThisWeek = HKSamplePredicate.quantitySample(type: stepType, predicate:thisWeek)
        
        let sumOfStepsQuery = HKStatisticsCollectionQueryDescriptor(predicate: stepsThisWeek, options: .cumulativeSum, anchorDate: startOfToday, intervalComponents: everyDay)
        
        let stepsCount = try await sumOfStepsQuery.result(for: healthStore)
        
        guard let startDate = startDate else { return }

        // Built locally and assigned once. Clearing `steps` before the query
        // blanked Today and History for its whole length (which read as "no
        // data"), and two overlapping calls each appended their own copy.
        var loaded: [Step] = []
        stepsCount.enumerateStatistics(from: startDate, to: endDate) { statistics, stop in
            let count = statistics.sumQuantity()?.doubleValue(for: .count())
            let step = Step(count: Int(count ?? 0), date: statistics.startDate)
            if step.count > 0 {
                loaded.append(step)
            }
        }
        // A newer call for a different range has started meanwhile; its
        // result is the one that should land.
        guard days == loadedDays else { return }
        steps = loaded
    }
    
    /// Asks once, for everything Gait Pro will ever read.
    ///
    /// This used to request `stepCount` alone. Widening it after the mobility
    /// dashboard shipped would have meant a second permission prompt for every
    /// existing buyer, so the full set goes in the first prompt even though
    /// most of it is not read yet.
    ///
    /// Nothing is written back: `toShare` stays empty, which is also what keeps
    /// the privacy label honest.
    func requestAuthorization() async {

        // A screenshot run must not stop on the Health permission sheet.
        if PreviewData.isEnabled {
            await refreshAccess()
            return
        }

        guard let healthStore = self.healthStore else { return }

        do {
            try await healthStore.requestAuthorization(toShare: [],
                                                       read: MobilityMetric.readTypes)
        } catch {
            lastError = error
        }
        await refreshAccess()
    }
    
}
#endif
