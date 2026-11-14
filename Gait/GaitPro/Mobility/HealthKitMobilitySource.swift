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

/// Reads the eight mobility metrics out of HealthKit.
///
/// One query shape serves all eight: a daily `.discreteAverage` collection over
/// the requested window. They are discrete measurements, so a day is summarised
/// by its average and never by its sum.
struct HealthKitMobilitySource: MobilityDataSource {

    let healthStore: HKHealthStore

    func series(for metric: MobilityMetric, days: Int) async throws -> MetricState {
        // Six-minute walk needs an Apple Watch, and steadiness needs an
        // iPhone 8 or newer, so on hardware that cannot produce a metric the
        // honest answer is not "keep walking".
        guard HKHealthStore.isHealthDataAvailable() else { return .unsupported }

        let calendar = Calendar.current
        let end = Date()
        guard let start = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: end)) else {
            return .collecting
        }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let samplePredicate = HKSamplePredicate.quantitySample(type: metric.quantityType,
                                                              predicate: predicate)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: samplePredicate,
            options: metric.statisticsOption,
            anchorDate: calendar.startOfDay(for: end),
            intervalComponents: DateComponents(day: 1)
        )

        let collection = try await descriptor.result(for: healthStore)

        var samples: [MobilitySample] = []
        collection.enumerateStatistics(from: start, to: end) { statistics, _ in
            guard let quantity = statistics.averageQuantity() else { return }
            samples.append(MobilitySample(date: statistics.startDate,
                                          value: quantity.doubleValue(for: metric.unit)))
        }

        // An authorized-but-empty result and a refused one are indistinguishable
        // through the query itself: HealthKit deliberately returns no data for
        // reads the user denied, rather than an error, so that an app cannot
        // detect a refusal. `authorizationStatus` only reports what was *asked*.
        // So an empty result is reported as collecting, and the refusal case is
        // resolved separately by the store.
        return samples.isEmpty ? .collecting : .ready(MobilitySeries(metric: metric, samples: samples))
    }
}

/// Deterministic synthetic history, for previews and screenshot runs.
///
/// The simulator has no mobility samples and never will, so this is the only
/// way to see the populated dashboard at all. Values sit inside the ranges
/// Apple published for its own older-adult validation cohort, so the layout is
/// exercised with numbers of a plausible size — they describe nobody.
struct FixtureMobilitySource: MobilityDataSource {

    /// Left collecting on purpose, so a screenshot always shows both a
    /// populated group and a teaching one.
    static let collectingMetrics: Set<MobilityMetric> = [.sixMinuteWalk, .steadiness]

    func series(for metric: MobilityMetric, days: Int) async throws -> MetricState {
        guard !Self.collectingMetrics.contains(metric) else { return .collecting }

        let baseline: Double = switch metric {
        case .walkingSpeed: 1.30
        case .stepLength: 0.68
        case .asymmetry: 0.028
        case .doubleSupport: 0.284
        case .steadiness: 0.62
        case .sixMinuteWalk: 430
        case .stairAscent: 0.42
        case .stairDescent: 0.48
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // A fixed wobble rather than a random one, so two runs produce the same
        // picture and screenshots can be compared.
        let samples = (0..<days).compactMap { offset -> MobilitySample? in
            guard let date = calendar.date(byAdding: .day, value: offset - days + 1, to: today) else {
                return nil
            }
            let phase = Double(offset)
            let wobble = sin(phase / 3.1) * 0.04 + sin(phase / 7.7) * 0.025
            // Walking speed climbs over the last three weeks, so a screenshot
            // shows one change past the noise next to metrics that held steady.
            let climb = metric == .walkingSpeed
                ? max(0, (phase - Double(days - 22)) / 22) * 0.26
                : 0
            return MobilitySample(date: date, value: baseline * (1 + wobble) + climb)
        }

        return .ready(MobilitySeries(metric: metric, samples: samples))
    }
}
#endif
