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
    /// "Your usual" per metric, where there is enough history for one.
    private(set) var baselines: [MobilityMetric: MobilityBaseline] = [:]
    /// This month so far against last month, per metric, for the summary card.
    private(set) var months: [MobilityMetric: MonthSummary.Comparison] = [:]
    private(set) var isLoading = false
    /// Whether Health exists here and whether its sheet has been answered.
    private(set) var access: HealthAccess = .asked

    private let source: MobilityDataSource
    private let healthStore: HKHealthStore?

    /// How far back each card's sparkline reaches.
    static let window = 30
    /// How far back the store reads: enough for a baseline's usual window.
    static let historyDays = MobilityBaseline.daysNeeded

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
            // No Health on this device. This used to fall back to the fixtures,
            // in release builds too, so a Mac or a Health-less iPad showed eight
            // invented measurements (and an "OK" steadiness label) as the
            // reader's own. Fixtures are for `PreviewData` runs only, which are
            // compiled out of release builds.
            self.source = UnsupportedMobilitySource()
            self.healthStore = nil
        }
    }

    /// Reads every metric, unless the same reading was made moments ago.
    ///
    /// `key` is whatever the caller's reading depends on (the Health access
    /// checks counter): the root reads at launch and the Mobility tab asks
    /// again when it first appears, and without this the same 8 x 71 days of
    /// queries ran twice. Pull to refresh passes `force`.
    func load(key: Int? = nil, force: Bool = false) async {
        if !force, let key, key == lastKey, let lastLoaded,
           Date.now.timeIntervalSince(lastLoaded) < Self.freshFor {
            return
        }
        lastKey = key
        lastLoaded = .now
        isLoading = true
        defer { isLoading = false }

        // HealthKit returns nothing rather than an error for reads the user
        // refused, so an empty result on its own cannot tell a refusal from a
        // genuinely empty week. What it *can* tell us is whether the sheet was
        // ever answered, which is worth saying plainly instead of advising
        // someone to walk more.
        //
        // This used to ask `authorizationStatus(for:)`, which reports *sharing*
        // status. Gait Pro shares nothing, so that answer said nothing about
        // reading: it labelled every metric "Health access off" before the
        // prompt and could never notice anything after it.
        access = await currentAccess()
        let notAsked = access == .notAsked

        for metric in MobilityMetric.allCases {
            do {
                var state = try await source.series(for: metric, days: Self.historyDays)
                if state.isCollecting, notAsked {
                    state = .notAsked
                }
                if let series = state.series {
                    baselines[metric] = MobilityBaseline.compute(metric: metric, samples: series.samples)
                    months[metric] = MonthSummary.compare(metric: metric, samples: series.samples)
                    state = .ready(series.lastDays(Self.window))
                } else {
                    baselines[metric] = nil
                    months[metric] = nil
                }
                states[metric] = state
            } catch {
                states[metric] = .collecting
                baselines[metric] = nil
                months[metric] = nil
            }
        }
        hasLoaded = true
    }

    private var lastKey: Int?
    private var lastLoaded: Date?
    static let freshFor: TimeInterval = 5 * 60

    /// Whether `load()` has finished at least once.
    private(set) var hasLoaded = false

    /// The month comparisons worth showing, in dashboard order.
    var monthComparisons: [MonthSummary.Comparison] {
        MobilityMetric.allCases.compactMap { months[$0] }
    }

    func baseline(for metric: MobilityMetric) -> MobilityBaseline? {
        baselines[metric]
    }

    /// Changes past the measurement's noise, in dashboard order.
    var changes: [MobilityBaseline] {
        MobilityMetric.allCases.compactMap { baselines[$0] }
            .filter { $0.verdict == .higher || $0.verdict == .lower }
    }

    /// The metrics a verdict could be given for that have a baseline at all,
    /// so "nothing changed" is only said when something was actually checked.
    var checkedMetrics: [MobilityBaseline] {
        MobilityMetric.allCases.compactMap { baselines[$0] }
            .filter { MobilityBaseline.makesCall(for: $0.metric) }
    }

    func state(for metric: MobilityMetric) -> MetricState {
        states[metric] ?? .collecting
    }

    /// Whether a group still has anything waiting, which is what decides if its
    /// teaching hint is shown at all.
    func collectingMetrics(in group: MobilityGroup) -> [MobilityMetric] {
        group.metrics.filter { state(for: $0).isCollecting }
    }

    private func currentAccess() async -> HealthAccess {
        if source is UnsupportedMobilitySource { return .unavailable }
        // Fixtures and injected sources have no Health store to ask.
        guard let healthStore else { return .asked }
        return await HealthAccess.current(healthStore)
    }
}

/// What a device without Health gets: an honest "not available" on every card.
struct UnsupportedMobilitySource: MobilityDataSource {
    func series(for metric: MobilityMetric, days: Int) async throws -> MetricState {
        .unsupported
    }
}
#endif
