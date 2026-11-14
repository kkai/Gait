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

/// One day's value for one metric.
nonisolated struct MobilitySample: Identifiable, Equatable, Sendable {
    let date: Date
    /// In the metric's HealthKit unit. Percentages are **fractions** here
    /// (0.03, not 3), exactly as HealthKit hands them over; converting for
    /// display is `MobilityMetric.format(_:)`'s job and nobody else's.
    let value: Double

    var id: Date { date }
}

/// A metric's recent history, oldest first.
nonisolated struct MobilitySeries: Equatable, Sendable {
    let metric: MobilityMetric
    let samples: [MobilitySample]

    var latest: MobilitySample? { samples.last }

    /// The samples from the last `days` days, which is what a sparkline draws
    /// when the store has read further back for a baseline.
    func lastDays(_ days: Int, now: Date = .now, calendar: Calendar = .current) -> MobilitySeries {
        guard let cutoff = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) else {
            return self
        }
        return MobilitySeries(metric: metric, samples: samples.filter { $0.date >= cutoff })
    }

    var average: Double? {
        guard !samples.isEmpty else { return nil }
        return samples.reduce(0) { $0 + $1.value } / Double(samples.count)
    }

    var range: (low: Double, high: Double)? {
        guard let low = samples.map(\.value).min(),
              let high = samples.map(\.value).max() else { return nil }
        return (low, high)
    }
}

/// Where a metric has got to.
///
/// The empty cases are the point of this type. On a typical iPhone-only user
/// most metrics are empty most of the time, and lumping every reason together
/// as "no data" throws away the only thing worth telling them: which of the
/// several quite different reasons applies, and whether they can do anything
/// about it.
nonisolated enum MetricState: Equatable, Sendable {
    /// Data exists.
    case ready(MobilitySeries)
    /// Nothing yet, but the reader could produce some. `MobilityGroup` explains
    /// how.
    case collecting
    /// This device cannot produce it at all, so no amount of walking will help.
    case unsupported
    /// The Health permission sheet has not been answered yet. Different from
    /// collecting, and fixed by asking rather than by walking. (A *refused*
    /// read cannot be detected at all; it looks like `.collecting`.)
    case notAsked

    var series: MobilitySeries? {
        if case .ready(let series) = self { return series }
        return nil
    }

    var isCollecting: Bool { self == .collecting }
}

/// Where a `MobilityStore` gets its numbers.
///
/// The seam exists so the dashboard can be built and screenshotted before any
/// real Health data does, and so the fixture path can stay deterministic. The
/// simulator will never have mobility samples no matter how correct the live
/// queries are.
protocol MobilityDataSource: Sendable {
    func series(for metric: MobilityMetric, days: Int) async throws -> MetricState
}
#endif
