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
import HealthKit

/// How each metric maps onto HealthKit.
///
/// Kept apart from the presentation side of `MobilityMetric` so the copy, which
/// App Review reads, stays readable without HealthKit noise around it.
extension MobilityMetric {

    var quantityTypeIdentifier: HKQuantityTypeIdentifier {
        switch self {
        case .walkingSpeed: .walkingSpeed
        case .stepLength: .walkingStepLength
        case .asymmetry: .walkingAsymmetryPercentage
        case .doubleSupport: .walkingDoubleSupportPercentage
        case .steadiness: .appleWalkingSteadiness
        case .sixMinuteWalk: .sixMinuteWalkTestDistance
        case .stairAscent: .stairAscentSpeed
        case .stairDescent: .stairDescentSpeed
        }
    }

    var quantityType: HKQuantityType {
        HKQuantityType(quantityTypeIdentifier)
    }

    /// The unit each sample is read in.
    ///
    /// Note that the three percentage types come back as a **fraction**, so
    /// `.percent()` yields 0.03 rather than 3. Anything showing these has to
    /// multiply by 100, which is the single easiest thing to get wrong here.
    var unit: HKUnit {
        switch self {
        case .walkingSpeed, .stairAscent, .stairDescent:
            HKUnit.meter().unitDivided(by: .second())
        case .stepLength, .sixMinuteWalk:
            HKUnit.meter()
        case .asymmetry, .doubleSupport, .steadiness:
            HKUnit.percent()
        }
    }

    /// All eight are discrete measurements, so a day is summarised by its
    /// average rather than its total. Summing walking speed would be nonsense.
    var statisticsOption: HKStatisticsOptions { .discreteAverage }

    /// Everything Gait Pro asks to read.
    ///
    /// Requested in one prompt, all eight at once, before the dashboard ships.
    /// Widening later would mean asking every existing buyer a second time.
    static var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [HKQuantityType(.stepCount)]
        for metric in MobilityMetric.allCases {
            types.insert(metric.quantityType)
        }
        // Not the walking steadiness *event* category: the OK / Low / Very Low
        // label comes from `HKAppleWalkingSteadinessClassification` on the
        // quantity, and nothing reads the events. Requesting a type the app
        // never uses is what guideline 5.1.1 rejects.
        return types
    }
}
#endif
