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

/// Pro's history: the depth the free app cannot reach.
///
/// The old UI switched between a list and a chart with a two-option, icon-only
/// segmented picker. The range is the thing worth switching, so that is what the
/// picker does now; the chart and the list are both always present.
///
/// The picker reloads the store for the chosen window. It previously did not:
/// `range` was held in state and never read, so switching to 90D highlighted a
/// different segment and showed the same seven days.
struct HistoryView: View {

    @Environment(HealthStore.self) private var healthStore
    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal

    @State private var range: Range = .initialFromLaunchArguments

    enum Range: String, CaseIterable, Identifiable {
        case week = "7D"
        case month = "30D"
        case quarter = "90D"
        case year = "1Y"

        var id: Self { self }

        /// Lets a verification run open a given range, since a segmented
        /// picker exposes no accessibility element to tap from the outside.
        static var initialFromLaunchArguments: Range {
            #if DEBUG
            if let raw = UserDefaults.standard.string(forKey: "GaitHistoryRange"),
               let match = Range.allCases.first(where: { $0.rawValue == raw }) {
                return match
            }
            #endif
            return .week
        }

        var days: Int {
            switch self {
            case .week: 7
            case .month: 30
            case .quarter: 90
            case .year: 365
            }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SkyBackgroundView()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandMetrics.s5) {
                        Picker("Range", selection: $range) {
                            ForEach(Range.allCases) { range in
                                Text(range.rawValue).tag(range)
                            }
                        }
                        .pickerStyle(.segmented)

                        if healthStore.steps.isEmpty {
                            ContentUnavailableView(
                                "No history yet",
                                systemImage: "chart.bar",
                                description: Text("Days appear here as Health collects them.")
                            )
                            .padding(.top, BrandMetrics.s7)
                        } else {
                            StepsChartView(steps: healthStore.steps)
                                .padding(BrandMetrics.s4)
                                .brandCard()

                            StepsListView(steps: healthStore.steps, limit: 14)
                                .padding(BrandMetrics.s4)
                                .brandCard()
                        }
                    }
                    .padding(.horizontal, BrandMetrics.s5)
                    .padding(.bottom, BrandMetrics.s7)
                    .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("History")
            .brandClearNavigationBar()
            .toolbar {
                if !healthStore.steps.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: StepsCSV(steps: healthStore.steps, goal: dailyStepGoal),
                                  preview: SharePreview("Steps, last \(range.rawValue)")) {
                            Label("Export CSV", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            // `task(id:)` reruns on every range change and cancels the previous
            // query, so a quick tap through the segments cannot land results
            // out of order.
            .task(id: range) {
                try? await healthStore.calculateSteps(days: range.days)
            }
        }
        .environment(\.brandVariant, .pro)
    }
}

#Preview {
    HistoryView()
        .environment(HealthStore())
}
#endif
