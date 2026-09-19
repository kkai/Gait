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
import Foundation
import HealthKit
import Observation

/// Resolves every mobility metric to a state the dashboard can render.
///
/// Deliberately Pro-only and physically outside `Shared/`, which documents the
/// entitlement boundary the whole paywall rests on: the free app has no
/// HealthKit entitlement, so this code could not function there even though it
/// is compiled into that binary.
@Observable
final class MobilityStore {

    private(set) var states: [MobilityMetric: MetricState] = [:]
    private(set) var isLoading = false

    private let source: MobilityDataSource
    private let healthStore: HKHealthStore?

    /// How far back each card's sparkline reaches.
    static let window = 30

    init(source: MobilityDataSource? = nil, healthStore: HKHealthStore? = nil) {
        if let source {
            self.source = source
            self.healthStore = healthStore
        } else if PreviewData.isEnabled {
            self.source = FixtureMobilitySource()
            self.healthStore = nil
        } else if HKHealthStore.isHealthDataAvailable() {
            let store = healthStore ?? HKHealthStore()
            self.source = HealthKitMobilitySource(healthStore: store)
            self.healthStore = store
        } else {
            self.source = FixtureMobilitySource()
            self.healthStore = nil
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        for metric in MobilityMetric.allCases {
            do {
                var state = try await source.series(for: metric, days: Self.window)
                // HealthKit returns nothing rather than an error for reads the
                // user refused, so an empty result on its own cannot tell a
                // refusal from a genuinely empty week. What it *can* tell us is
                // whether we ever asked: `.notDetermined` means the prompt has
                // not been answered, which is worth saying plainly instead of
                // advising someone to walk more.
                if state.isCollecting, isDenied(metric) {
                    state = .denied
                }
                states[metric] = state
            } catch {
                states[metric] = .collecting
            }
        }
    }

    func state(for metric: MobilityMetric) -> MetricState {
        states[metric] ?? .collecting
    }

    /// Whether a group still has anything waiting, which is what decides if its
    /// teaching hint is shown at all.
    func collectingMetrics(in group: MobilityGroup) -> [MobilityMetric] {
        group.metrics.filter { state(for: $0).isCollecting }
    }

    private func isDenied(_ metric: MobilityMetric) -> Bool {
        guard let healthStore else { return false }
        return healthStore.authorizationStatus(for: metric.quantityType) == .notDetermined
    }
}
#endif
