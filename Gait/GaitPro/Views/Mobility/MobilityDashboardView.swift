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

/// Pro's headline screen: how you walk, rather than how much.
///
/// Metrics are grouped by what produces them, and the hint explaining how to
/// produce them is written once per group and disappears as the group fills up.
/// See `MobilityGroup`.
struct MobilityDashboardView: View {

    @Environment(MobilityStore.self) private var store
    @Environment(HealthStore.self) private var healthStore
    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal
    @State private var walks: [WalkRecord] = []

    var body: some View {
        NavigationStack {
            ZStack {
                SkyBackgroundView()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandMetrics.s6) {
                        intro
                        accessNotice
                        if store.access == .asked, store.hasLoaded {
                            UsualRangeCard(store: store)
                            MonthSummaryCard(store: store,
                                             totals: healthStore.dailyTotals,
                                             goal: dailyStepGoal,
                                             walks: walks)
                        }

                        ForEach(MobilityGroup.allCases) { group in
                            MobilityGroupView(group: group, store: store)
                        }

                        disclaimer
                    }
                    .padding(.horizontal, BrandMetrics.s5)
                    .padding(.bottom, BrandMetrics.s7)
                    .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Mobility")
            .brandClearNavigationBar()
            // Keyed on access so the cards re-resolve once the first-launch
            // Health sheet is answered, instead of staying "not shared".
            .task(id: healthStore.accessChecks) { await store.load(key: healthStore.accessChecks) }
            .refreshable { await store.load(key: healthStore.accessChecks, force: true) }
            .onAppear { walks = WalkLog.records() }
        }
        .environment(\.brandVariant, .pro)
    }

    private var intro: some View {
        Text("Eight measurements of how you walk, computed by Apple Health on your iPhone and Apple Watch.")
            .font(BrandType.metricLabel)
            .foregroundStyle(BrandPalette.inkSecondary)
    }

    /// Said once, above the cards, when the reason they are empty is the same
    /// for all of them.
    @ViewBuilder
    private var accessNotice: some View {
        switch store.access {
        case .unavailable:
            noticeText("Health is not available on this device, so there are no measurements to show. "
                       + "Gait Pro shows them on an iPhone where Health records them.")
                .padding(BrandMetrics.s4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
        case .notAsked:
            VStack(alignment: .leading, spacing: BrandMetrics.s3) {
                noticeText("These measurements come from Health. Gait Pro can show them once you allow it to read them. "
                           + "It never writes anything to Health.")
                Button("Allow Health Access") {
                    Task { await healthStore.requestAuthorization() }
                }
                .font(BrandType.metricLabel)
                .brandButton()
                .tint(BrandPalette.mark)
            }
            .padding(BrandMetrics.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        case .asked:
            EmptyView()
        }
    }

    private func noticeText(_ text: String) -> some View {
        Text(text)
            .font(BrandType.metricLabel)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Required by App Review 1.4.1, which asks health apps to point people at a
    /// clinician rather than at themselves.
    private var disclaimer: some View {
        Text("Gait Pro reads and visualises measurements taken by Apple Health. "
             + "It is not a medical device and does not diagnose anything. "
             + "Talk to a doctor before making decisions about your health.")
            .font(BrandType.caption)
            .foregroundStyle(BrandPalette.inkSecondary)
    }
}

/// One group of metrics, with a single shared hint underneath.
struct MobilityGroupView: View {

    var group: MobilityGroup
    var store: MobilityStore

    private var collecting: [MobilityMetric] { store.collectingMetrics(in: group) }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            header

            VStack(spacing: BrandMetrics.s3) {
                ForEach(group.metrics) { metric in
                    MobilityMetricCardView(metric: metric,
                                           state: store.state(for: metric),
                                           baseline: store.baseline(for: metric))
                }
            }

            if !collecting.isEmpty {
                hint
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(group.title)
                .font(BrandType.sectionTitle)
                .foregroundStyle(BrandPalette.ink)
            Text(group.source)
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.inkSecondary)
        }
    }

    /// The teaching state, once per group, and only while something in it is
    /// still waiting.
    ///
    /// Named rather than generic: once part of a group has arrived, "still
    /// collecting step length and double support" is worth more than re-teaching
    /// the metrics that are already coming in.
    private var hint: some View {
        HStack(alignment: .top, spacing: BrandMetrics.s2) {
            Image(systemName: "hourglass")
                .font(.caption)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                if collecting.count < group.metrics.count {
                    Text("Still collecting \(collectingNames).")
                        .font(BrandType.caption.weight(.semibold))
                }
                Text(group.collectingHint)
                    .font(BrandType.caption)
            }
        }
        .foregroundStyle(BrandPalette.mark)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BrandMetrics.s3)
        .background(BrandPalette.mark.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: BrandMetrics.radiusSmall,
                                         style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var collectingNames: String {
        ListFormatter.localizedString(byJoining: collecting.map { $0.title.lowercased() })
    }
}

/// One metric: its current value, thirty days of it, and what it measures.
struct MobilityMetricCardView: View {

    var metric: MobilityMetric
    var state: MetricState
    var baseline: MobilityBaseline? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            HStack(alignment: .firstTextBaseline) {
                Label(metric.title, systemImage: metric.symbol)
                    .font(BrandType.sectionTitle)
                    .foregroundStyle(.primary)

                Spacer(minLength: BrandMetrics.s2)

                status
            }

            if let series = state.series, let latest = series.latest {
                HStack(alignment: .bottom, spacing: BrandMetrics.s3) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(metric.format(latest.value))
                            .font(BrandType.hero(size: 30))
                            .foregroundStyle(BrandPalette.mark)
                        if let label = metric.classification(for: latest.value) {
                            Text(label)
                                .font(BrandType.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    MobilitySparklineView(series: series)
                        .frame(height: 44)
                        .frame(maxWidth: .infinity)
                }
                .padding(.vertical, BrandMetrics.s1)
            }

            if let baseline {
                BaselineLine(baseline: baseline)
            }

            if let note = noiseFloorNote {
                Text(note)
                    .font(BrandType.caption)
                    .foregroundStyle(BrandPalette.inkSecondary)
            }

            Text(metric.explanation)
                .font(BrandType.metricLabel)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BrandMetrics.s4)
        .brandCard()
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var status: some View {
        switch state {
        case .ready:
            EmptyView()
        case .collecting:
            Text("Collecting")
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.mark)
        case .unsupported:
            Text("Not available on this device")
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
        case .notAsked:
            Text("Not shared with Gait Pro yet")
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Says out loud what the shaded band on the sparkline means.
    ///
    /// Apple publishes a minimum detectable change for these metrics and then
    /// draws every daily wobble at full confidence anyway. When a month's whole
    /// spread sits under that figure, the honest reading is that nothing
    /// measurable happened, and saying so is more useful than a line that looks
    /// eventful. Phrased as a fact about the measurement, never about the
    /// reader's health.
    private var noiseFloorNote: String? {
        // A baseline line already says whether the change is past the noise.
        guard baseline == nil,
              let series = state.series,
              let spread = series.range.map({ $0.high - $0.low }),
              let noise = metric.minimumDetectableChange,
              spread < noise else { return nil }
        return "This month's variation is smaller than Health can reliably distinguish."
    }

    /// The sparkline is a `Canvas` and invisible to VoiceOver, so whatever it
    /// shows has to be said in words.
    private var accessibilityValue: String {
        // A baseline line already says whether the change is past the noise.
        guard baseline == nil,
              let series = state.series, let latest = series.latest else {
            return "No measurements yet"
        }
        var parts = [metric.format(latest.value)]
        if let label = metric.classification(for: latest.value) {
            parts.append(label)
        }
        if let average = series.average {
            parts.append("30-day average \(metric.format(average))")
        }
        if let baseline {
            parts.append("usual \(metric.format(baseline.usual)), last two weeks \(metric.format(baseline.lately))")
            parts.append(baseline.sentence)
        }
        return parts.joined(separator: ", ")
    }
}

/// "Usual 1.21 m/s · last 2 weeks 1.27 m/s", and what that difference is.
struct BaselineLine: View {
    var baseline: MobilityBaseline

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s1) {
                // A filled badge rather than a hairline arrow: at caption
                // size the bare arrow was the lightest thing on the card,
                // though it marks the one line that says something moved.
                if baseline.verdict == .higher || baseline.verdict == .lower {
                    Image(systemName: baseline.verdict == .higher
                          ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(BrandPalette.mark)
                        .accessibilityHidden(true)
                }
                Text("Usual \(baseline.metric.format(baseline.usual)) · last 2 weeks \(baseline.metric.format(baseline.lately))")
                    .monospacedDigit()
            }
            .font(BrandType.caption.weight(.semibold))
            .foregroundStyle(.primary)
            Text(baseline.sentence)
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The top of the dashboard: what moved past the noise lately, if anything.
///
/// Said only about metrics that were actually checked. With no baseline for
/// any of them yet, the card says what it is waiting for instead of
/// announcing that nothing changed.
struct UsualRangeCard: View {
    var store: MobilityStore

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            Text("Compared with your usual")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)

            if store.checkedMetrics.isEmpty {
                Text("Gait Pro compares your last two weeks with the eight weeks before them. "
                     + "That needs about ten weeks of walking speed and step length in Health.")
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.secondary)
            } else if store.changes.isEmpty {
                Text("Nothing outside your usual range. Walking speed and step length are both "
                     + "within what Health can measure reliably.")
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.changes, id: \.metric) { change in
                    Label {
                        // The metric's name carries the weight; the numbers
                        // after it are the evidence.
                        let numbers = "(\(change.metric.format(change.usual)) → \(change.metric.format(change.lately)))"
                        Text("\(Text(change.metric.title).fontWeight(.semibold)): \(change.directionWord ?? "different") lately \(numbers)")
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: change.verdict == .higher
                              ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(BrandPalette.mark)
                    }
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.primary)
                }
                Text("Past Apple's measurement noise. Many things move these, from shoes to a busy week; "
                     + "talk to a doctor if a change worries you.")
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    MobilityDashboardView()
        .environment(HealthStore())
        .environment(MobilityStore())
}
#endif
