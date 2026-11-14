import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// The Lock Screen and Dynamic Island face of a guided walk.
///
/// Everything time-based is drawn from `start` and the plan with timer views,
/// so the activity keeps moving while the app is suspended in a pocket. The
/// only thing the app has to push is the step count, which it does whenever
/// it runs.
nonisolated struct WalkActivityAttributes: ActivityAttributes {

    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var steps: Int
        /// Set on the final update, so the activity can show the walk as done
        /// for the moment it lingers on the Lock Screen.
        var ended: Bool = false
    }

    var plan: WalkPlan
    var start: Date

    var end: Date { start.addingTimeInterval(plan.duration) }
}
#endif
