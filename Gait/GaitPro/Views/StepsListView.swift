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
import SwiftUI

/// The days behind the chart, as plain rows.
///
/// Renamed from `StepListView` to match its own filename, and turned from a
/// `List` into a stack: it now sits inside a card on the history screen, and a
/// scrolling list nested in a scroll view fights itself.
struct StepsListView: View {

    let steps: [Step]
    /// Most recent rows to show. A year's range would otherwise put 365 rows
    /// inside a card, which is a list nobody scrolls and a lot of layout.
    var limit: Int = 14

    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal

    private var ordered: [Step] {
        Array(steps.sorted { $0.date > $1.date }.prefix(limit))
    }

    private var isTruncated: Bool { steps.count > limit }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Days")
                    .font(BrandType.sectionTitle)
                    .foregroundStyle(.primary)
                if isTruncated {
                    Spacer(minLength: BrandMetrics.s2)
                    // Say what is being left out rather than silently showing
                    // a slice as though it were everything.
                    Text("most recent \(limit) of \(steps.count)")
                        .font(BrandType.caption)
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(ordered) { step in
                let metGoal = step.count >= dailyStepGoal
                HStack(spacing: BrandMetrics.s3) {
                    // Days that met the goal are marked by shape as well as
                    // colour, so the distinction survives Differentiate Without
                    // Color — a filled versus hollow dot said nothing before.
                    Image(systemName: metGoal ? "checkmark.circle.fill" : "circle")
                        .font(.caption)
                        .foregroundStyle(metGoal ? BrandPalette.chartBar : BrandPalette.chartBarMuted)

                    Text(step.count, format: .number)
                        .font(BrandType.metricValue)
                        .foregroundStyle(.primary)

                    Spacer(minLength: BrandMetrics.s3)

                    Text(step.date.formatted(date: .abbreviated, time: .omitted))
                        .font(BrandType.metricLabel)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(metGoal ? "Goal met" : "Below goal")
            }
        }
    }
}

#Preview {
    ZStack {
        SkyBackgroundView()
        StepsListView(steps: PreviewData.history(days: 30))
            .padding(BrandMetrics.s4)
            .brandCard()
            .padding()
    }
}
#endif
