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
    @State private var walks: [WalkRecord] = []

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

                        if !walks.isEmpty {
                            WalksListView(walks: walks)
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
                if !healthStore.steps.isEmpty || !walks.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            if !healthStore.steps.isEmpty {
                                ShareLink(item: StepsCSV(steps: healthStore.steps, goal: dailyStepGoal),
                                          preview: SharePreview("Steps, last \(range.rawValue)")) {
                                    Label("Steps CSV", systemImage: "shoeprints.fill")
                                }
                            }
                            if !walks.isEmpty {
                                ShareLink(item: WalksCSV(walks: walks),
                                          preview: SharePreview("Walks")) {
                                    Label("Walks CSV", systemImage: "figure.walk")
                                }
                            }
                        } label: {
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
            .onAppear { walks = WalkLog.records() }
        }
        .environment(\.brandVariant, .pro)
    }
}

/// Every guided walk Pro has kept, newest first; each opens its summary.
struct WalksListView: View {
    var walks: [WalkRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("Walks")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)
            ForEach(walks) { walk in
                NavigationLink {
                    ZStack {
                        SkyBackgroundView()
                        ScrollView {
                            WalkSummaryContent(record: walk)
                                .padding(BrandMetrics.s5)
                                .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .navigationTitle(walk.start.formatted(date: .abbreviated, time: .omitted))
                    .navigationBarTitleDisplayMode(.inline)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(walk.plan.title) · \(walk.minutes) min")
                                .font(BrandType.metricLabel)
                                .foregroundStyle(.primary)
                            Text(walk.start.formatted(date: .abbreviated, time: .shortened))
                                .font(BrandType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(walk.steps.formatted()) steps")
                                .font(BrandType.metricLabel.monospacedDigit())
                                .foregroundStyle(.primary)
                            Text("\(walk.minutesAtCadence) min at \(WalkPlan.briskCadence)+")
                                .font(BrandType.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    HistoryView()
        .environment(HealthStore())
}
#endif
