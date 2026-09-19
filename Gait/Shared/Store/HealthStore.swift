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
    var currentStep: CurrentStep = CurrentStep(count: 0, date: Date(), distance: 0.0, pace: 0.0, floorUp: 0.0, floorDown: 0.0, cadence: 0.0)
    var healthStore: HKHealthStore?
    var lastError: Error?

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
        }
    }

    func initializePodometer() {
        if PreviewData.isEnabled {
            PreviewData.stage { [weak self] step in self?.currentStep = step }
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
                self?.currentStep = step
            }
        }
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
        try? await calculateSteps(days: loadedDays)
    }

    /// - Parameter days: how far back to read. The History screen's range
    ///   picker drives this; it used to be hardcoded to 7, so the picker
    ///   changed the highlighted segment and nothing else.
    func calculateSteps(days: Int = 7) async throws {
        loadedDays = days

        // Neither a pedometer nor Health samples exist on the simulator, so a
        // screenshot or preview run serves fixtures instead. See `PreviewData`.
        if PreviewData.isEnabled {
            PreviewData.stage { [weak self] step in self?.currentStep = step }
            steps = PreviewData.history(days: days)
            return
        }

        guard let healthStore = self.healthStore else { return }

        // Rebuilt from scratch each time. Appending to whatever was already
        // there duplicated every row on a second call.
        steps.removeAll()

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
        
        stepsCount.enumerateStatistics(from: startDate, to: endDate) { statistics, stop in
            let count = statistics.sumQuantity()?.doubleValue(for: .count())
            let step = Step(count: Int(count ?? 0), date: statistics.startDate)
            if step.count > 0 {
                // add the step in steps collection
                self.steps.append(step)
            }
        }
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
        if PreviewData.isEnabled { return }

        guard let healthStore = self.healthStore else { return }

        do {
            try await healthStore.requestAuthorization(toShare: [],
                                                       read: MobilityMetric.readTypes)
        } catch {
            lastError = error
        }
    }
    
}
#endif
