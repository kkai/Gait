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
    @Environment(MobilityStore.self) private var mobilityStore
    @Environment(\.openURL) private var openURL

    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal
    @State private var showingSettings = false
    /// Counts pulls to refresh, so the hero can walk the trail in again.
    @State private var heroReplay = 0
    @State private var walk = WalkSession()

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
                        WalkCardView(session: walk)
                        week
                        if !healthStore.dailyTotals.isEmpty {
                            goalDays
                        }
                    }
                    .padding(.horizontal, BrandMetrics.s5)
                    .padding(.bottom, BrandMetrics.s7)
                    .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
                // See `ContentView`: the pull reloads, then the trail walks in
                // again so the gesture is seen to do something.
                .refreshable {
                    await healthStore.refreshToday()
                    heroReplay += 1
                }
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
        .walkSessionCover(walk) { usualSpeed }
        // Pro strokes its unearned prints, matching the stroked arc on its icon.
        .environment(\.brandVariant, .pro)
    }

    // MARK: - Hero

    private var hero: some View {
        TrailHeroView(stepCount: step.count,
                      goal: dailyStepGoal,
                      emptySubtitle: emptySubtitle,
                      replay: heroReplay) {
            if healthStore.motionAvailability == .needsPermission {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .font(BrandType.metricLabel)
                .brandButton()
                .tint(BrandPalette.mark)
                .padding(.top, BrandMetrics.s2)
            }
        }
    }

    /// Today's count comes from the pedometer, so these are the free app's
    /// three reasons for an empty trail. It used to say "take a few steps" to
    /// someone who had refused Motion, or was holding an iPad.
    private var emptySubtitle: String {
        switch healthStore.motionAvailability {
        case .counting:
            return "Take a few steps to start today's trail"
        case .needsPermission:
            return "Gait Pro needs Motion & Fitness access to count today's steps"
        case .unsupported:
            return "This device cannot count steps"
        }
    }

    // MARK: - Walk

    /// Under a walk's summary: the reader's usual walking speed, from Health.
    /// Health measures it during everyday walking, not this walk, so it is
    /// labelled as the usual level rather than as this walk's result.
    @ViewBuilder
    private var usualSpeed: some View {
        if let baseline = mobilityStore.baseline(for: .walkingSpeed) {
            VStack(alignment: .leading, spacing: BrandMetrics.s1) {
                Label("Your walking speed", systemImage: MobilityMetric.walkingSpeed.symbol)
                    .font(BrandType.sectionTitle)
                    .foregroundStyle(.primary)
                BaselineLine(baseline: baseline)
                Text("Measured by Health during everyday walking, not during this walk.")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(BrandMetrics.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        }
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

            if !healthStore.steps.isEmpty {
                WeekStripView(days: weekDays, goal: dailyStepGoal)
                    .frame(height: 96)
            } else {
                weekEmpty
            }
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    /// The last seven days, a zero for each day Health has no steps for, and
    /// today raised to the pedometer's count so the bar matches the hero.
    private var weekDays: [(date: Date, count: Int)] {
        var totals = DailyTotals(healthStore.steps.map { ($0.date, $0.count) })
        totals.raise(step.date, to: step.count)
        return totals.days(7)
    }

    // MARK: - Goal days

    private var goalDays: some View {
        GoalCalendarView(totals: healthStore.dailyTotals, goal: dailyStepGoal)
            .padding(BrandMetrics.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
    }

    /// Why there is no week to draw, which is one of three quite different
    /// things. A refusal cannot be told apart from an empty week (HealthKit
    /// hides it on purpose), so the "nothing yet" copy names both, kindly.
    @ViewBuilder
    private var weekEmpty: some View {
        switch healthStore.access {
        case .unavailable:
            weekNote("Health is not available on this device, so there are no past days to show. "
                     + "Today's count above still works if this device can count steps.")
        case .notAsked:
            VStack(alignment: .leading, spacing: BrandMetrics.s3) {
                weekNote("Gait Pro reads your daily steps from Health to show your week. "
                         + "It never writes anything to Health.")
                Button("Allow Health Access") {
                    Task {
                        await healthStore.requestAuthorization()
                        try? await healthStore.calculateSteps(days: healthStore.loadedDays)
                        await healthStore.loadGoalDays()
                    }
                }
                .font(BrandType.metricLabel)
                .brandButton()
                .tint(BrandPalette.mark)
            }
        case .asked:
            if healthStore.hasLoadedSteps {
                weekNote("No steps from Health for these days yet. They appear here as Health records them. "
                         + "If nothing arrives, check that Gait Pro may read Steps in \(HealthAccess.settingsPath).")
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("Loading your week")
            }
        }
    }

    private func weekNote(_ text: String) -> some View {
        Text(text)
            .font(BrandType.metricLabel)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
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
        .environment(MobilityStore())
}
#endif
