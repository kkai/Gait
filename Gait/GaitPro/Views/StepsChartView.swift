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
//
//  StepsChartView.swift
//  Gait Pro
//
//  Real Swift Charts bar chart of daily step history, replacing the previous
//  text-only "chart" tab. Each bar is a day; a dashed rule marks the goal so
//  the user can see at a glance which days cleared it.
//

import SwiftUI
import Charts

struct StepsChartView: View {

    let steps: [Step]

    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal

    private var chartSteps: [Step] {
        steps.sorted { $0.date < $1.date }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("Daily steps")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)

            if chartSteps.isEmpty {
                ContentUnavailableView(
                    "No history yet",
                    systemImage: "chart.bar",
                    description: Text("Walk a little and check back to see your daily steps.")
                )
            } else {
                Chart {
                    ForEach(chartSteps) { step in
                        BarMark(
                            x: .value("Day", step.date, unit: .day),
                            y: .value("Steps", step.count)
                        )
                        .foregroundStyle(step.count >= dailyStepGoal ? BrandPalette.chartBar : BrandPalette.chartBarMuted)
                        .cornerRadius(4)
                    }

                    RuleMark(y: .value("Goal", dailyStepGoal))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                        .foregroundStyle(BrandPalette.inkSecondary)
                        // Leading, because the y-axis labels sit on the trailing
                        // edge and a trailing annotation lands on top of them.
                        .annotation(position: .top, alignment: .leading) {
                            Text("Goal \(dailyStepGoal.formatted())")
                                .font(BrandType.caption)
                                .foregroundStyle(BrandPalette.inkSecondary)
                        }
                }
                // The axis has to survive a year as well as a week: striding by
                // day over 365 points draws a label per pixel and renders as a
                // grey smear.
                .chartXAxis {
                    if chartSteps.count <= 8 {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                        }
                    } else if chartSteps.count <= 45 {
                        AxisMarks(values: .stride(by: .weekOfYear)) { _ in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    } else {
                        AxisMarks(values: .stride(by: .month)) { _ in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                        }
                    }
                }
                .frame(height: 220)
            }
        }
    }
}

#Preview {
    ZStack {
        SkyBackgroundView()
        StepsChartView(steps: PreviewData.history(days: 30))
            .padding(BrandMetrics.s4)
            .brandCard()
            .padding()
    }
}
#endif
