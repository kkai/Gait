// Pro-only. Compiled out of the free app entirely. See the note at the top of
// `MobilityStore.swift` for why every file under GaitPro/ carries this guard.
#if GAITPRO
import Foundation
import HealthKit

/// How far Gait Pro has got with Health, as far as it is allowed to know.
///
/// Gait Pro only reads, and HealthKit deliberately hides whether a read was
/// allowed: a refused read looks exactly like an empty one. So there is no
/// "denied" case here, because the app cannot know it. What it *can* know is
/// whether Health exists on this device and whether the permission sheet has
/// been answered, which is what `statusForAuthorizationRequest` reports.
///
/// `authorizationStatus(for:)` is no use for this: it reports *sharing*
/// (writing) status, and Gait Pro asks to write nothing.
nonisolated enum HealthAccess: Equatable, Sendable {
    /// This device has no Health store at all (some iPads, a Mac running the
    /// iPad app, some managed devices). Nothing will ever arrive.
    case unavailable
    /// The permission sheet has not been answered yet, so asking is the fix.
    case notAsked
    /// The sheet was answered. Whether reads were allowed stays private, so an
    /// empty result means "nothing yet, or access is off in Health".
    case asked

    init(healthDataAvailable: Bool, requestStatus: HKAuthorizationRequestStatus?) {
        guard healthDataAvailable else {
            self = .unavailable
            return
        }
        switch requestStatus {
        case .shouldRequest: self = .notAsked
        case .unnecessary: self = .asked
        // `.unknown`, or the status call failing: treat as answered, so the
        // app never nags with an Allow button the system will not act on.
        default: self = .asked
        }
    }

    /// Asks Health, never throwing: a failed check is reported as `.asked`.
    static func current(_ healthStore: HKHealthStore?) async -> HealthAccess {
        guard HKHealthStore.isHealthDataAvailable(), let healthStore else {
            return .unavailable
        }
        let status = try? await healthStore.statusForAuthorizationRequest(toShare: [],
                                                                          read: MobilityMetric.readTypes)
        return HealthAccess(healthDataAvailable: true, requestStatus: status)
    }

    /// Where a reader turns Gait Pro's read access back on. Said in words
    /// because there is no documented way to open that screen directly.
    static let settingsPath = "Health → Sharing → Apps → Gait Pro"
}
#endif
