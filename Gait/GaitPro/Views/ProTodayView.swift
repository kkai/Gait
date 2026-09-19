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

/// Pro's today screen: the same trail as the free app, in the stroked
/// treatment its icon uses, plus the week the free app cannot show.
struct ProTodayView: View {

    @Environment(HealthStore.self) private var healthStore

    @AppStorage(GoalDefaults.key) private var dailyStepGoal = GoalDefaults.defaultGoal
    @State private var showingSettings = false

    private var step: CurrentStep { healthStore.currentStep }

    var body: some View {
        NavigationStack {
            ZStack {
                SkyBackgroundView()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandMetrics.s6) {
                        hero
                        if step.count > 0 {
                            metrics
                        }
                        week
                    }
                    .padding(.horizontal, BrandMetrics.s5)
                    .padding(.bottom, BrandMetrics.s7)
                    .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
                .refreshable { await healthStore.refreshToday() }
            }
            .navigationTitle("Gait Pro")
            .brandClearNavigationBar()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                GoalSettingsView()
            }
        }
        // Pro strokes its unearned prints, matching the stroked arc on its icon.
        .environment(\.brandVariant, .pro)
    }

    // MARK: - Hero

    private var hero: some View {
        TrailHeroView(stepCount: step.count,
                      goal: dailyStepGoal,
                      emptySubtitle: "Take a few steps to start today's trail")
    }

    // MARK: - Metrics

    private var metrics: some View {
        BrandGlassGroup {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: BrandMetrics.s3)],
                      spacing: BrandMetrics.s3) {
                if step.distance > 0 {
                    ProMetricChip(label: "Distance",
                                  value: Measurement(value: step.distance, unit: UnitLength.meters)
                                      .formatted(.measurement(width: .abbreviated, usage: .road)))
                }
                if step.pace > 0 {
                    ProMetricChip(label: "Speed",
                                  value: Measurement(value: 3.6 / step.pace,
                                                     unit: UnitSpeed.kilometersPerHour)
                                      .formatted(.measurement(width: .abbreviated)))
                }
                if step.cadence > 0 {
                    ProMetricChip(label: "Cadence",
                                  value: "\(Int((step.cadence * 60).rounded())) spm")
                }
                if step.floorUp > 0 {
                    ProMetricChip(label: "Floors", value: "\(Int(step.floorUp))")
                }
            }
        }
    }

    // MARK: - Week

    /// The last seven days at a glance. The deep charts live in History; this is
    /// the shape of the week, not a place to read values off.
    private var week: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("This week")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)

            if healthStore.steps.isEmpty {
                Text("Days appear here as Health collects them.")
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.secondary)
            } else {
                WeekStrip(steps: Array(healthStore.steps.suffix(7)), goal: dailyStepGoal)
                    .frame(height: 96)
            }
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

/// Seven capsules, one per day, height proportional to steps.
///
/// Fed `suffix(7)` deliberately: `HealthStore.steps` is shared with the History
/// tab, which can now load up to a year into it, and this strip would otherwise
/// try to draw 365 capsules across a card.
private struct WeekStrip: View {
    var steps: [Step]
    var goal: Int

    private var peak: Int {
        max(goal, steps.map(\.count).max() ?? goal)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: BrandMetrics.s2) {
            ForEach(steps) { day in
                VStack(spacing: BrandMetrics.s1) {
                    GeometryReader { proxy in
                        let fraction = peak > 0 ? Double(day.count) / Double(peak) : 0
                        VStack {
                            Spacer(minLength: 0)
                            Capsule()
                                .fill(day.count >= goal
                                      ? BrandPalette.chartBar
                                      : BrandPalette.chartBarMuted)
                                .frame(height: max(4, proxy.size.height * fraction))
                        }
                    }
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(BrandType.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue("\(day.count.formatted()) steps")
            }
        }
    }
}

private struct ProMetricChip: View {
    var label: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(BrandType.metricValue)
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .padding(BrandMetrics.s3)
        .brandCard(radius: BrandMetrics.radiusSmall)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ProTodayView()
        .environment(HealthStore())
}
#endif
