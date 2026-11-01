import SwiftUI
import UIKit

/// Gait, free: one screen, one number, no account and no Health permission.
///
/// The composition follows the app icon. The trail climbs from the lower left
/// to the upper right, which leaves the upper left empty — so that is where the
/// count goes. The goal arc waits at the end of the trail.
struct ContentView: View {

    @State private var motionStore = CoreMotionStore()
    @State private var showingPayment = false

    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var step: CurrentStep { motionStore.currentStep }

    var body: some View {
        ZStack {
            SkyBackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: BrandMetrics.s6) {
                    wordmark
                    hero
                    if step.count > 0 {
                        metrics
                    }
                    goalPresets
                    provenance
                    upsell
                }
                .padding(.horizontal, BrandMetrics.s5)
                .padding(.bottom, BrandMetrics.s7)
                .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
        }
        .refreshable { motionStore.initializePodometer() }
        // Coming back to the foreground restarts the count from today's
        // midnight. Without this an app left open overnight kept adding to
        // yesterday, because the start date was fixed when it first appeared.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { motionStore.initializePodometer() }
        }
        .onAppear {
            motionStore.initializePodometer()
            if PreviewData.scene == "tipjar" { showingPayment = true }
        }
        .sheet(isPresented: $showingPayment) { PaymentView() }
        .onChange(of: dailyStepGoal) { WidgetBridge.reload() }
    }

    // MARK: - Wordmark

    private var wordmark: some View {
        Text("Gait")
            .font(BrandType.display)
            .foregroundStyle(BrandPalette.ink)
            .padding(.top, BrandMetrics.s5)
    }

    // MARK: - Hero

    private var hero: some View {
        TrailHeroView(stepCount: step.count,
                      goal: dailyStepGoal,
                      emptySubtitle: emptySubtitle) {
            if motionStore.availability == .needsPermission {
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

    /// Three different reasons for an empty trail, and only one of them is
    /// "keep walking".
    private var emptySubtitle: String {
        switch motionStore.availability {
        case .counting:
            return "Take a few steps to start today's trail"
        case .needsPermission:
            return "Gait needs Motion & Fitness access to count your steps"
        case .unsupported:
            return "This device cannot count steps"
        }
    }

    // MARK: - Metrics

    /// One container, so the chips read as a single group of glass rather than
    /// three unrelated panes. Container spacing stays under the layout spacing
    /// or neighbouring shapes merge into a blob.
    private var metrics: some View {
        // A grid rather than a row: four chips across a phone leaves each one
        // too narrow for its value, and "109 spm" truncated rather than shrank.
        // Adaptive columns give two up on a phone and four on an iPad.
        BrandGlassGroup {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: BrandMetrics.s3)],
                      spacing: BrandMetrics.s3) {
                if step.distance > 0 {
                    MetricChip(label: "Distance",
                               value: Measurement(value: step.distance, unit: UnitLength.meters)
                                   .formatted(.measurement(width: .abbreviated,
                                                           usage: .road)))
                }
                if step.pace > 0 {
                    // `CMPedometerData.currentPace` is *seconds per metre*, so
                    // the old label of "m/s" was reporting its reciprocal.
                    MetricChip(label: "Speed",
                               value: Measurement(value: 3.6 / step.pace,
                                                  unit: UnitSpeed.kilometersPerHour)
                                   .formatted(.measurement(width: .abbreviated)))
                }
                if step.cadence > 0 {
                    // Captured by the store since forever and never shown.
                    MetricChip(label: "Cadence",
                               value: "\(Int((step.cadence * 60).rounded())) spm")
                }
                if step.floorUp > 0 {
                    MetricChip(label: "Floors", value: "\(Int(step.floorUp))")
                }
            }
        }
    }

    // MARK: - Goal

    /// Presets rather than a free-text goal. The editable goal is Pro's, and a
    /// fixed 10,000 for everyone else was never a considered default so much as
    /// the one nobody got round to changing.
    private var goalPresets: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            Text("Daily goal")
                .font(BrandType.sectionTitle)
                .foregroundStyle(BrandPalette.ink)
            HStack(spacing: BrandMetrics.s2) {
                ForEach([5_000, 8_000, 10_000, 12_000], id: \.self) { preset in
                    GoalPresetButton(preset: preset,
                                     isSelected: dailyStepGoal == preset) {
                        withAnimation(BrandMotion.valueChange(reduceMotion: reduceMotion)) {
                            dailyStepGoal = preset
                        }
                    }
                }
            }
        }
    }

    // MARK: - Positioning

    /// The single biggest complaint in this category is step counts disagreeing
    /// between iPhone, Watch and Health, which comes from merging sources. Gait
    /// has exactly one source, so it says so.
    private var provenance: some View {
        Label("Counted on this iPhone. No Health access, no account, nothing to reconcile.",
              systemImage: "iphone")
            .font(BrandType.caption)
            .foregroundStyle(BrandPalette.inkSecondary)
            .labelStyle(.titleAndIcon)
    }

    // MARK: - Pro

    private var upsell: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("Gait Pro")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)
            Text("Your full history, and how you walk rather than just how much.")
                .font(BrandType.metricLabel)
                .foregroundStyle(.secondary)

            HStack(spacing: BrandMetrics.s3) {
                Link(destination: URL(string: "itms-apps://apps.apple.com/app/gait-pro/id6502754730")!) {
                    Text("Get Gait Pro")
                        .font(BrandType.metricLabel)
                        .padding(.vertical, BrandMetrics.s1)
                        .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .tint(BrandPalette.mark)

                Button("Tip jar") { showingPayment = true }
                    .font(BrandType.metricLabel)
                    .brandButton()
            }
        }
        .padding(BrandMetrics.s4)
        .brandCard()
    }
}

/// One goal preset.
///
/// The selected and unselected states are separate `buttonStyle` calls rather
/// than a ternary: `.glassProminent` and `.glass` are different concrete types,
/// so they cannot be chosen inline.
private struct GoalPresetButton: View {
    var preset: Int
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Group {
            if isSelected {
                button.brandProminentButton()
            } else {
                button.brandButton()
            }
        }
        .tint(BrandPalette.mark)
        .accessibilityLabel("\(preset.formatted()) step goal")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var button: some View {
        Button(action: action) {
            Text(preset.formatted(.number.notation(.compactName)))
                .font(BrandType.metricLabel)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BrandMetrics.s2)
        }
    }
}

/// One live reading from the pedometer.
private struct MetricChip: View {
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
                // Four chips across a phone is tight. Shrinking beats wrapping
                // a two-word value onto a second line and leaving the chips at
                // different heights.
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
    ContentView()
}
