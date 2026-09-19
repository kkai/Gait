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

/// How each metric's raw HealthKit value becomes something readable.
extension MobilityMetric {

    /// A value in this metric's HealthKit unit, formatted for display.
    ///
    /// The percentage metrics are the trap: HealthKit reports them as a
    /// **fraction**, so walking asymmetry arrives as 0.03 and has to be
    /// multiplied by 100 before it means "3%". Getting this backwards would put
    /// a number thirty times too small in front of someone reading it as health
    /// information, which is exactly the sort of mistake Guideline 1.4.1 exists
    /// to catch.
    func format(_ value: Double) -> String {
        switch self {
        case .walkingSpeed, .stairAscent, .stairDescent:
            Measurement(value: value, unit: UnitSpeed.metersPerSecond)
                .formatted(.measurement(width: .abbreviated,
                                        usage: .asProvided,
                                        numberFormatStyle: .number.precision(.fractionLength(2))))
        case .stepLength:
            Measurement(value: value, unit: UnitLength.meters)
                .converted(to: .centimeters)
                .formatted(.measurement(width: .abbreviated,
                                        usage: .asProvided,
                                        numberFormatStyle: .number.precision(.fractionLength(0))))
        case .sixMinuteWalk:
            Measurement(value: value, unit: UnitLength.meters)
                .formatted(.measurement(width: .abbreviated, usage: .road))
        case .asymmetry, .doubleSupport, .steadiness:
            value.formatted(.percent.precision(.fractionLength(value < 0.1 ? 1 : 0)))
        }
    }

    /// Apple's own classification for walking steadiness, read from the system
    /// rather than from a table of thresholds.
    ///
    /// Apple does not publish the numeric cutoffs. The figures circulating on
    /// blogs are unverified, so hardcoding them would be inventing health
    /// thresholds. `HKAppleWalkingSteadinessClassification` answers correctly
    /// and stays correct if Apple ever moves them.
    func classification(for value: Double) -> String? {
        guard self == .steadiness else { return nil }
        let quantity = HKQuantity(unit: .percent(), doubleValue: value)
        guard let classification = try? HKAppleWalkingSteadinessClassification(for: quantity) else {
            return nil
        }
        // Apple's labels, verbatim. Paraphrasing a health classification is
        // both less accurate and more exposed under 1.4.1.
        switch classification {
        case .ok: return "OK"
        case .low: return "Low"
        case .veryLow: return "Very Low"
        @unknown default: return nil
        }
    }
}
#endif
