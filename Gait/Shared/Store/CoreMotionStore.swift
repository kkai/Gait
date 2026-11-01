//
//  CoreMotionStore.swift
//  Gait (Free)
//
//  Simple CoreMotion-only step tracking without HealthKit dependency
//

import Foundation
import OSLog
import CoreMotion
import Observation

/// One logger for the motion stack. `print` writes to stdout, which is
/// invisible on a real device and unfilterable in Console; `Logger` is
/// categorised, level-aware and costs nothing when nobody is listening.
nonisolated let motionLog = Logger(subsystem: "de.kaikunze.gait", category: "motion")

enum CoreMotionError: Error {
    case pedometerNotAvailable
}

@Observable
class CoreMotionStore {

    var currentStep: CurrentStep = CurrentStep(count: 0, date: Date(), distance: 0.0, pace: 0.0, floorUp: 0.0, floorDown: 0.0, cadence: 0.0)
    var lastError: Error?

    private let pedometer = CMPedometer()

    /// Why the trail might be empty.
    ///
    /// The old UI had one empty state that told everyone to take a few steps
    /// and allow access, which is wrong in two of the three cases and leaves a
    /// user who refused Motion staring at a screen that never changes.
    enum Availability: Equatable {
        /// Counting, or at least able to.
        case counting
        /// Motion access was refused or is restricted. Fixable in Settings.
        case needsPermission
        /// This device cannot count steps at all, so nothing will help.
        case unsupported
    }

    var availability: Availability { Self.currentAvailability }

    /// Shared with Gait Pro's `HealthStore`, whose Today hero counts with the
    /// same pedometer and has the same three reasons to be empty.
    static var currentAvailability: Availability {
        if PreviewData.isEnabled { return .counting }
        guard CMPedometer.isStepCountingAvailable() else { return .unsupported }
        switch CMPedometer.authorizationStatus() {
        case .denied, .restricted: return .needsPermission
        default: return .counting
        }
    }

    /// Counting steps is the only capability this store cannot do without.
    ///
    /// It used to gate on `isPedometerEventTrackingAvailable()` — which is about
    /// pause and resume *events*, not step counting — and on
    /// `isDistanceAvailable()`. On any device missing either, the app refused to
    /// count steps at all, when it could perfectly well have counted them and
    /// left distance at zero. The optional capabilities are read per-sample
    /// below, where a nil already falls back cleanly.
    private var isPedometerAvailable: Bool {
        CMPedometer.isStepCountingAvailable()
    }

    func initializePodometer() {
        // The simulator has no pedometer, so a screenshot or preview run serves
        // fixtures instead. See `PreviewData`.
        if PreviewData.isEnabled {
            PreviewData.stage { [weak self] step in self?.apply(step) }
            return
        }

        guard isPedometerAvailable else {
            motionLog.notice("pedometer unavailable on this device")
            lastError = CoreMotionError.pedometerNotAvailable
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

    /// Shows a new count and hands it to the widgets, which cannot run a
    /// pedometer session of their own.
    private func apply(_ step: CurrentStep) {
        currentStep = step
        WidgetBridge.publishToday(step.count)
    }

    func stopPedometerUpdates() {
        pedometer.stopUpdates()
        motionLog.debug("pedometer updates stopped")
    }

    deinit {
        stopPedometerUpdates()
    }
}