import SwiftUI
import StoreKit
import UIKit

/// The full-screen walk: live while it runs, then its summary.
///
/// `extra` sits under the summary's numbers. Gait puts its one honest line
/// about Pro there; Gait Pro puts the reader's usual walking speed from
/// Health. The view itself stays the same code in both apps.
struct WalkSessionView<Extra: View>: View {

    var session: WalkSession
    @ViewBuilder var extra: Extra

    @State private var confirmingEnd = false
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            SkyBackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: BrandMetrics.s5) {
                    switch session.stage {
                    case .finished(let record):
                        WalkSummaryContent(record: record) { extra }
                        Button {
                            session.dismissSummary()
                        } label: {
                            Text("Done")
                                .font(BrandType.metricLabel.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, BrandMetrics.s1)
                        }
                        .brandProminentButton()
                        .tint(BrandPalette.mark)
                    default:
                        running
                    }
                }
                .padding(.horizontal, BrandMetrics.s5)
                .padding(.vertical, BrandMetrics.s5)
                .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
        }
        // The cue at every change of pace, while the screen is up. With the
        // app in a pocket the scheduled notification gives it instead.
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: session.phaseIndex) { old, new in
            old != nil && new != nil
        }
        .sensoryFeedback(.warning, trigger: session.nudges)
        .sensoryFeedback(.success, trigger: session.stage == .running) { old, new in old && !new }
        // VoiceOver hears the change the haptic marks for everyone else.
        .onChange(of: session.phaseIndex) { old, new in
            guard old != nil, new != nil, let phase = session.phase else { return }
            AccessibilityNotification.Announcement(phaseDescription(phase)).post()
        }
        .onChange(of: session.reviewRequests) {
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                requestReview()
            }
        }
    }

    // MARK: - Running

    private var running: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s5) {
            VStack(alignment: .leading, spacing: BrandMetrics.s1) {
                Text(session.plan.title)
                    .font(BrandType.display)
                    .foregroundStyle(BrandPalette.ink)
                Text(session.plan.subtitle)
                    .font(BrandType.metricLabel)
                    .foregroundStyle(BrandPalette.inkSecondary)
            }

            phaseHeader

            VStack(alignment: .leading, spacing: BrandMetrics.s2) {
                WalkPhaseBar(plan: session.plan, height: 10)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(BrandPalette.ink)
                                .frame(width: 3, height: 18)
                                .offset(x: max(0, proxy.size.width * session.progress - 1.5), y: -4)
                        }
                    }
                // Elapsed and remaining rather than a clock time: the walk is
                // measured in minutes, and a time of day under a 9:41 status
                // bar made the screenshots look wrong.
                HStack {
                    Text(Duration.seconds(session.elapsed).formatted(.time(pattern: .minuteSecond)))
                    Spacer()
                    Text("\(minutesLeft) min left")
                }
                .font(BrandType.caption.monospacedDigit())
                .foregroundStyle(BrandPalette.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Walk progress")
            .accessibilityValue("\(Int(session.progress * 100)) percent, \(minutesLeft) minutes left")

            cadenceCard

            HStack(spacing: BrandMetrics.s3) {
                stat("Steps", session.steps.formatted())
                if let distance = session.distance, distance > 0 {
                    stat("Distance", Measurement(value: distance, unit: UnitLength.meters)
                        .formatted(.measurement(width: .abbreviated, usage: .road)))
                }
            }

            cueNote

            Button(role: .destructive) {
                confirmingEnd = true
            } label: {
                Text("End walk")
                    .font(BrandType.metricLabel)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, BrandMetrics.s1)
            }
            .brandButton()
            .confirmationDialog("End this walk now?", isPresented: $confirmingEnd, titleVisibility: .visible) {
                Button("End walk", role: .destructive) { session.endEarly() }
                Button("Keep walking", role: .cancel) {}
            }
        }
    }

    private var phaseHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.phase?.pace.title ?? "Done")
                    .font(BrandType.hero(size: 44))
                    .foregroundStyle(BrandPalette.mark)
                if session.plan.kind == .intervals, let phase = session.phase {
                    Text("Round \(phase.round) of \(session.plan.rounds)")
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.ink)
                }
            }
            Spacer()
            Text(timerInterval: session.now...max(session.now, session.phaseEnd), countsDown: true)
                .font(BrandType.hero(size: 34))
                .foregroundStyle(BrandPalette.ink)
                .multilineTextAlignment(.trailing)
        }
        // Spelled out: a combined element would read the timer's digits
        // without saying what they count down to.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.phase.map(phaseDescription) ?? "Walk done")
        .accessibilityValue(phaseTimeLeft)
    }

    private var minutesLeft: Int {
        Int((max(0, session.plan.duration - session.elapsed) / 60).rounded(.up))
    }

    private func phaseDescription(_ phase: WalkPlan.Phase) -> String {
        session.plan.kind == .intervals
            ? "\(phase.pace.title), round \(phase.round) of \(session.plan.rounds)"
            : phase.pace.title
    }

    private var phaseTimeLeft: String {
        let left = Int(max(0, session.phaseEnd.timeIntervalSince(session.now)))
        return Duration.seconds(left).formatted(.units(allowed: [.minutes, .seconds], width: .wide)) + " left"
    }

    /// What reaches a phone in a pocket, said truthfully.
    @ViewBuilder
    private var cueNote: some View {
        if session.cuesAllowed == false {
            VStack(alignment: .leading, spacing: BrandMetrics.s2) {
                Label("Notifications are off for Gait, so the pace cues only come while this screen is on.",
                      systemImage: "bell.slash")
                    .font(BrandType.caption)
                    .foregroundStyle(BrandPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Turn On in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
                .font(BrandType.caption.weight(.semibold))
                .brandButton()
                .tint(BrandPalette.mark)
            }
        } else {
            Text(session.liveActivitiesAllowed
                 ? "Cues arrive as notifications while your iPhone is in your pocket, and the walk stays on your Lock Screen."
                 : "Cues arrive as notifications while your iPhone is in your pocket. Live Activities are off, so the walk does not show on your Lock Screen.")
                .font(BrandType.caption)
                .foregroundStyle(BrandPalette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The number the walk is about, against the line it is measured by.
    private var cadenceCard: some View {
        let line = Double(WalkPlan.briskCadence)
        let scaleMax = 140.0
        let isBrisk = session.phase?.pace == .brisk
        return VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s2) {
                Text(session.cadence > 0 ? "\(session.cadence)" : "–")
                    .font(BrandType.hero(size: 64))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                Text("steps a minute")
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.2))
                    Capsule()
                        .fill(BrandPalette.mark)
                        .frame(width: width * min(1, Double(session.cadence) / scaleMax))
                    Rectangle()
                        .fill(Color.primary)
                        .frame(width: 2, height: 22)
                        .offset(x: width * line / scaleMax - 1)
                }
            }
            .frame(height: 12)
            .animation(.easeOut(duration: 0.4), value: session.cadence)
            .accessibilityHidden(true)

            Text(cadenceHint(isBrisk: isBrisk))
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Cadence")
        .accessibilityValue(session.cadence > 0 ? "\(session.cadence) steps a minute" : "Not walking")
    }

    private func cadenceHint(isBrisk: Bool) -> String {
        if session.cadence == 0 {
            return "Starts as soon as you walk."
        }
        if isBrisk {
            return session.cadence >= WalkPlan.briskCadence
                ? "On the line or above it. Keep this pace."
                : "Under \(WalkPlan.briskCadence). Quicker, shorter steps get you there."
        }
        return "Easy phase. Any comfortable pace."
    }

    private func stat(_ label: String, _ value: String) -> some View {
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
        .padding(BrandMetrics.s3)
        .brandCard(radius: BrandMetrics.radiusSmall)
        .accessibilityElement(children: .combine)
    }
}

/// A finished walk, as numbers. Also what Pro's History shows for a past walk.
struct WalkSummaryContent<Extra: View>: View {

    var record: WalkRecord
    var showsHeading = true
    @ViewBuilder var extra: Extra

    /// CADENCE-Adults, the study that put moderate walking at about 100 steps
    /// a minute.
    static var sourceURL: URL { URL(string: "https://doi.org/10.1186/s12966-019-0769-6")! }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s4) {
            if showsHeading {
                VStack(alignment: .leading, spacing: BrandMetrics.s1) {
                    Text(record.completed ? "Walk done" : "Walk ended")
                        .font(BrandType.display)
                        .foregroundStyle(BrandPalette.ink)
                    Text("\(record.plan.title) · \(record.minutes) min")
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.inkSecondary)
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: BrandMetrics.s3)],
                      spacing: BrandMetrics.s3) {
                chip("Steps", record.steps.formatted())
                chip("At \(WalkPlan.briskCadence)+ a minute",
                     "\(record.minutesAtCadence) of \(record.minutes) min")
                if let average = record.briskCadence {
                    chip(record.plan.kind == .intervals ? "Brisk phases" : "Average",
                         "\(average) steps/min")
                }
                if let distance = record.distance, distance > 0 {
                    chip("Distance", Measurement(value: distance, unit: UnitLength.meters)
                        .formatted(.measurement(width: .abbreviated, usage: .road)))
                }
            }

            extra

            HStack(alignment: .top, spacing: BrandMetrics.s2) {
                Image(systemName: "info.circle")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Researchers use \(WalkPlan.briskCadence) steps a minute as the mark of a brisk walk.")
                    Link("Read the study", destination: Self.sourceURL)
                        .font(BrandType.caption.weight(.semibold))
                }
            }
            .font(BrandType.caption)
            .foregroundStyle(BrandPalette.inkSecondary)
        }
    }

    private func chip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(BrandType.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(BrandType.metricValue)
                .foregroundStyle(.primary)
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

extension WalkSummaryContent where Extra == EmptyView {
    init(record: WalkRecord, showsHeading: Bool = true) {
        self.init(record: record, showsHeading: showsHeading) { EmptyView() }
    }
}

extension View {
    /// Shows the walk full screen for as long as one is running or its
    /// summary is up, and picks up a walk under way on every return to the
    /// foreground.
    func walkSessionCover<Extra: View>(_ session: WalkSession,
                                       @ViewBuilder extra: @escaping () -> Extra) -> some View {
        modifier(WalkSessionCover(session: session, extra: extra))
    }
}

private struct WalkSessionCover<Extra: View>: ViewModifier {
    var session: WalkSession
    var extra: () -> Extra

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: Binding(get: { session.isActive }, set: { _ in })) {
                WalkSessionView(session: session, extra: extra)
            }
            .onAppear { session.restore() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { session.restore() }
            }
            // Siri or Control Center asked for a walk while the app was
            // already in front, so there is no scene change to catch it.
            .onReceive(NotificationCenter.default.publisher(for: WalkIntentBridge.didRequest)) { _ in
                session.restore()
            }
    }
}
