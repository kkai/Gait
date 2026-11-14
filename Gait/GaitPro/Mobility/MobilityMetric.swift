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

/// The eight mobility measurements Apple computes, and everything a card needs
/// to present one.
///
/// One enum carrying title, symbol and explanation is what stops eight cards
/// becoming eight bespoke views.
///
/// **Copy discipline (App Review 1.4.1 / 5.1.3).** Every string here describes
/// what is *measured*, never what it means for the reader's health. Gait Pro
/// does not measure any of this — Apple does, on iPhone and Apple Watch — and
/// saying so plainly is both true and the strongest position to be in if a
/// reviewer asks. Walking steadiness in particular uses Apple's own OK / Low /
/// Very Low labels, and its thresholds are read from the system at runtime
/// rather than hardcoded, because Apple does not publish the numbers.
nonisolated enum MobilityMetric: String, CaseIterable, Identifiable, Sendable {
    case walkingSpeed
    case stepLength
    case asymmetry
    case doubleSupport
    case steadiness
    case sixMinuteWalk
    case stairAscent
    case stairDescent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walkingSpeed: "Walking speed"
        case .stepLength: "Step length"
        case .asymmetry: "Walking asymmetry"
        case .doubleSupport: "Double support"
        case .steadiness: "Walking steadiness"
        case .sixMinuteWalk: "Six-minute walk"
        case .stairAscent: "Stair ascent speed"
        case .stairDescent: "Stair descent speed"
        }
    }

    var symbol: String {
        switch self {
        case .walkingSpeed: "speedometer"
        case .stepLength: "ruler"
        case .asymmetry: "arrow.left.arrow.right"
        case .doubleSupport: "shoeprints.fill"
        case .steadiness: "figure.walk.motion"
        case .sixMinuteWalk: "timer"
        case .stairAscent: "arrow.up.forward"
        case .stairDescent: "arrow.down.forward"
        }
    }

    /// What the number is. Descriptive only — no interpretation, no outcome.
    var explanation: String {
        switch self {
        case .walkingSpeed:
            "How fast you walk on flat ground, averaged over the day."
        case .stepLength:
            "The distance between one foot landing and the other."
        case .asymmetry:
            "The share of your walking time where one foot moves differently from the other."
        case .doubleSupport:
            "The share of each step where both feet are on the ground at once."
        case .steadiness:
            "Apple's estimate of your balance and coordination while walking, "
            + "reported as OK, Low or Very Low."
        case .sixMinuteWalk:
            "Apple's estimate of how far you could walk on flat ground in six minutes."
        case .stairAscent:
            "How fast you climb a flight of stairs."
        case .stairDescent:
            "How fast you come down a flight of stairs."
        }
    }

    var group: MobilityGroup {
        MobilityGroup.allCases.first { $0.metrics.contains(self) } ?? .walking
    }
}

/// Metrics that appear together because they *arrive* together.
///
/// The grouping is by what the reader has to do to produce the data, not by
/// what the numbers mean. That is what lets the teaching hint be written once
/// per group instead of once per card: four identical paragraphs about carrying
/// your iPhone in a pocket, stacked down a fresh install, taught nothing the
/// first one had not already said.
///
/// It also gives the dashboard an order. Eight flat cards are a list; four
/// groups are an explanation of where mobility data comes from.
nonisolated enum MobilityGroup: String, CaseIterable, Identifiable, Sendable {
    case walking
    case balance
    case endurance
    case stairs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walking: "Walking pattern"
        case .balance: "Balance"
        case .endurance: "Endurance"
        case .stairs: "Stairs"
        }
    }

    var metrics: [MobilityMetric] {
        switch self {
        case .walking: [.walkingSpeed, .stepLength, .asymmetry, .doubleSupport]
        case .balance: [.steadiness]
        case .endurance: [.sixMinuteWalk]
        case .stairs: [.stairAscent, .stairDescent]
        }
    }

    /// Where this group's data comes from, in one line under the heading.
    var source: String {
        switch self {
        case .walking, .balance, .stairs: "Measured by your iPhone"
        case .endurance: "Measured by your Apple Watch"
        }
    }

    /// What the reader can do to make these measurements appear. Shown once per
    /// group, and only while something in it is still collecting.
    var collectingHint: String {
        switch self {
        case .walking:
            "Carry your iPhone in a pocket while you walk. These four are measured "
            + "during steady walking on flat ground, so running and uphill hikes "
            + "produce nothing."
        case .balance:
            "Needs about two weeks of regular walking with your iPhone in a pocket."
        case .endurance:
            "Needs an Apple Watch worn at least three days this week, eight hours a day."
        case .stairs:
            "Recorded when you take a flight of stairs with your iPhone in a pocket."
        }
    }
}
extension MobilityMetric {

    /// Apple's published minimum detectable change, in this metric's HealthKit
    /// unit, from its own validation of these measurements against a pressure
    /// mat. Movement smaller than this is not distinguishable from noise.
    ///
    /// `nil` where Apple published no figure, in which case no band is drawn
    /// rather than one being invented.
    nonisolated var minimumDetectableChange: Double? {
        switch self {
        case .walkingSpeed: 0.14          // m/s
        case .stepLength: 0.08            // m
        case .doubleSupport: 0.032        // fraction, about 3.2 percentage points
        case .asymmetry, .steadiness, .sixMinuteWalk, .stairAscent, .stairDescent: nil
        }
    }
}

#endif
