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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // The three numerals scale with Dynamic Type. At fixed sizes they stayed
    // put while the title around them grew, so at accessibility sizes the
    // phase word ended up smaller than the plan's name.
    @ScaledMetric(relativeTo: .largeTitle) private var phaseSize: CGFloat = 48
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 40
    @ScaledMetric(relativeTo: .largeTitle) private var cadenceSize: CGFloat = 64

    /// The walk ran to its end or was ended after the first minute. A walk
    /// ended inside its first minute is discarded and goes straight back to
    /// idle, which is not a success.
    private var isFinished: Bool {
        if case .finished = session.stage { return true }
        return false
    }

    var body: some View {
        ZStack {
            SkyBackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: BrandMetrics.s5) {
                    switch session.stage {
                    case .finished(let record):
                        WalkSummaryContent(record: record, celebrates: true) { extra }
                        Button {
                            session.dismissSummary()
                        } label: {
                            Text("Done")
                                .font(BrandType.metricLabel.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, BrandMetrics.s1)
                        }
                        .brandMarkProminentButton()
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
        .sensoryFeedback(.success, trigger: isFinished) { old, new in !old && new }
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
            // The plan's name is context, not the headline: the phase word
            // below is what a glance mid-stride is for, so it gets the
            // largest type on the screen and the title steps down to title2.
            VStack(alignment: .leading, spacing: 2) {
                Text(session.plan.title)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(BrandPalette.ink)
                Text(session.plan.subtitle)
                    .font(BrandType.metricLabel)
                    .foregroundStyle(BrandPalette.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: BrandMetrics.s4) {
                phaseHeader
                progressTrack
            }

            cadenceCard

            stats

            cueNote

            Button(role: .destructive) {
                confirmingEnd = true
            } label: {
                Label("End walk", systemImage: "stop.fill")
                    .font(BrandType.metricLabel.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, BrandMetrics.s1)
            }
            .brandDestructiveButton()
            .confirmationDialog("End this walk now?", isPresented: $confirmingEnd, titleVisibility: .visible) {
                Button("End walk", role: .destructive) { session.endEarly() }
                Button("Keep walking", role: .cancel) {}
            }
        }
    }

    private var phaseHeader: some View {
        // Side by side at ordinary sizes; stacked at accessibility sizes,
        // where the two numerals no longer fit on one line together.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BrandMetrics.s2))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: BrandMetrics.s3))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s2) {
                    // The pace as a shape as well as a word: hare and tortoise
                    // tell the two phases apart from arm's length and without
                    // colour. The bounce lands with the phase-change haptic.
                    if let pace = session.phase?.pace {
                        Image(systemName: pace == .brisk ? "hare.fill" : "tortoise.fill")
                            .font(.system(size: phaseSize * 0.62, weight: .semibold))
                            .foregroundStyle(BrandPalette.mark)
                            .symbolEffect(.bounce, value: reduceMotion ? 0 : (session.phaseIndex ?? 0))
                            .accessibilityHidden(true)
                    }
                    Text(session.phase?.pace.title ?? "Done")
                        .font(BrandType.hero(size: phaseSize))
                        .foregroundStyle(BrandPalette.mark)
                        .contentTransition(.interpolate)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                if session.plan.kind == .intervals, let phase = session.phase {
                    Text("Round \(phase.round) of \(session.plan.rounds)")
                        .font(BrandType.metricLabel.weight(.medium))
                        .foregroundStyle(BrandPalette.ink)
                        .contentTransition(.numericText(value: Double(phase.round)))
                }
            }
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                Text(timerInterval: session.now...max(session.now, session.phaseEnd), countsDown: true)
                    .font(BrandType.hero(size: countdownSize))
                    .foregroundStyle(BrandPalette.ink)
                    // A timer text sizes itself for its widest value, so the
                    // alignment is what keeps "1:32" against the edge.
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                if let next = nextPhaseWord {
                    Text(next)
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.inkSecondary)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: session.phaseIndex)
        // Spelled out: a combined element would read the timer's digits
        // without saying what they count down to.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.phase.map(phaseDescription) ?? "Walk done")
        .accessibilityValue([phaseTimeLeft, nextPhaseWord].compactMap { $0 }.joined(separator: ", "))
    }

    /// What the countdown counts down to, so it cannot be mistaken for the
    /// walk's own time left, which the track below shows.
    private var nextPhaseWord: String? {
        guard let index = session.phaseIndex else { return nil }
        let phases = session.plan.phases
        guard index + 1 < phases.count else { return "until the end" }
        return "then \(phases[index + 1].pace.title)"
    }

    /// The phases with the walk's position on them, and the minutes either
    /// side of it.
    private var progressTrack: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            WalkPhaseBar(plan: session.plan, height: 10)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        // A thumb rather than a hairline: a 3pt line was easy
                        // to lose against the brisk segments. The halo in the
                        // sky's colour separates it from whichever segment it
                        // sits on, in both appearances.
                        Capsule()
                            .fill(BrandPalette.ink)
                            .frame(width: 4, height: 20)
                            .padding(1.5)
                            .background(Capsule().fill(Color.brandSkyBottom))
                            .offset(x: min(max(0, proxy.size.width * session.progress - 3.5),
                                           max(0, proxy.size.width - 7)),
                                    y: -6.5)
                            .animation(reduceMotion ? nil : .linear(duration: 1), value: session.progress)
                    }
                }
                .padding(.vertical, BrandMetrics.s1)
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
    }

    /// Steps and distance. One glass group, as the metric chips on Today are.
    private var stats: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: BrandMetrics.s3))
            : AnyLayout(HStackLayout(spacing: BrandMetrics.s3))
        return BrandGlassGroup {
            layout {
                stat("Steps", session.steps.formatted())
                if let distance = session.distance, distance > 0 {
                    stat("Distance", Measurement(value: distance, unit: UnitLength.meters)
                        .formatted(.measurement(width: .abbreviated, usage: .road)))
                }
            }
        }
        .animation(BrandMotion.valueChange(reduceMotion: reduceMotion), value: session.steps)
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
        let isBrisk = session.phase?.pace == .brisk
        let onLine = isBrisk && session.cadence >= WalkPlan.briskCadence
        return VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s2) {
                    cadenceNumeral
                    cadenceUnit
                }
                VStack(alignment: .leading, spacing: 0) {
                    cadenceNumeral
                    cadenceUnit
                }
            }

            CadenceGauge(cadence: session.cadence, reduceMotion: reduceMotion)
                .accessibilityHidden(true)

            // A tick when a brisk phase is on the line: the state is said by
            // a shape, not only by where the bar ends.
            Label {
                Text(cadenceHint(isBrisk: isBrisk))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                if onLine {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .labelStyle(CadenceHintLabelStyle(showsIcon: onLine))
            .font(BrandType.caption)
            .foregroundStyle(.secondary)
            .animation(BrandMotion.valueChange(reduceMotion: reduceMotion), value: onLine)
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Cadence")
        .accessibilityValue(session.cadence > 0 ? "\(session.cadence) steps a minute" : "Not walking")
    }

    private var cadenceNumeral: some View {
        Text(session.cadence > 0 ? "\(session.cadence)" : "–")
            .font(BrandType.hero(size: min(cadenceSize, 104)))
            .foregroundStyle(.primary)
            // Rolls up or down with the reading, the way the step count does
            // on Today, instead of popping from one number to the next.
            .contentTransition(.numericText(value: Double(session.cadence)))
            .animation(BrandMotion.valueChange(reduceMotion: reduceMotion), value: session.cadence)
    }

    private var cadenceUnit: some View {
        Text("steps a minute")
            .font(BrandType.metricLabel)
            .foregroundStyle(.secondary)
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

/// The cadence bar with the 100 line drawn through it and labelled.
///
/// The line used to be a 2pt rule the colour of the text, which vanished
/// where the bar's fill ran past it. It is now a solid notch that stands
/// proud of the track on both sides, with a gap cut around it and its number
/// underneath, so it reads whether the bar is short of it or past it.
private struct CadenceGauge: View {
    var cadence: Int
    var reduceMotion: Bool

    @ScaledMetric(relativeTo: .caption2) private var labelHeight: CGFloat = 14

    private let scaleMax = 140.0
    private let track: CGFloat = 12
    /// Clearance either side of the notch.
    private let gap: CGFloat = 4

    private func bar(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.secondary.opacity(0.2))
            Capsule()
                .fill(BrandPalette.mark)
                .frame(width: max(track, width * min(1, Double(cadence) / scaleMax)))
                .opacity(cadence > 0 ? 1 : 0)
        }
        .frame(height: track)
    }

    var body: some View {
        let line = Double(WalkPlan.briskCadence) / scaleMax
        VStack(alignment: .leading, spacing: BrandMetrics.s1) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let x = width * line
                ZStack(alignment: .leading) {
                    // The bar twice, each copy masked to one side of the
                    // notch, which leaves a clean gap around it. (A
                    // destination-out cut does not survive the glass
                    // card's vibrancy; masks do.)
                    bar(width: width)
                        .mask(alignment: .leading) {
                            Rectangle().frame(width: max(0, x - gap))
                        }
                    bar(width: width)
                        .mask(alignment: .trailing) {
                            Rectangle().frame(width: max(0, width - x - gap))
                        }
                    // Ink, not `.primary`: on glass `.primary` turns
                    // vibrant and half transparent, and the notch is a
                    // graphic that has to stay solid.
                    Capsule()
                        .fill(BrandPalette.ink)
                        .frame(width: 3, height: track + 12)
                        .offset(x: x - 1.5)
                }
                .frame(height: track + 12)
            }
            .frame(height: track + 12)
            .animation(BrandMotion.valueChange(reduceMotion: reduceMotion), value: cadence)

            GeometryReader { proxy in
                Text("\(WalkPlan.briskCadence)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .frame(width: 40)
                    .offset(x: proxy.size.width * line - 20)
            }
            .frame(height: labelHeight)
        }
    }
}

/// The hint under the cadence gauge, with room for its tick only when the
/// tick is showing, so the text does not sit indented beside nothing.
private struct CadenceHintLabelStyle: LabelStyle {
    var showsIcon: Bool
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s1) {
            if showsIcon { configuration.icon }
            configuration.title
        }
    }
}

/// A finished walk, as numbers. Also what Pro's History shows for a past walk.
struct WalkSummaryContent<Extra: View>: View {

    var record: WalkRecord
    var showsHeading = true
    /// The moment a walk ends, rather than a look back at one in History:
    /// only then does the tick bounce.
    var celebrates = false
    @ViewBuilder var extra: Extra

    /// CADENCE-Adults, the study that put moderate walking at about 100 steps
    /// a minute.
    static var sourceURL: URL { URL(string: "https://doi.org/10.1186/s12966-019-0769-6")! }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Scales with Dynamic Type, so at accessibility sizes the grid drops to
    /// one column instead of truncating "114 steps/min" in two narrow ones.
    @ScaledMetric(relativeTo: .title3) private var chipMinimum: CGFloat = 140
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s4) {
            if showsHeading {
                VStack(alignment: .leading, spacing: BrandMetrics.s1) {
                    // A walk run to its end gets a tick that lands with the
                    // success haptic; one ended early gets neither.
                    if record.completed, celebrates {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(BrandPalette.mark)
                            .symbolEffect(.bounce, value: appeared)
                            .padding(.bottom, BrandMetrics.s1)
                            .accessibilityHidden(true)
                    }
                    Text(record.completed ? "Walk done" : "Walk ended")
                        .font(BrandType.display)
                        .foregroundStyle(BrandPalette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(record.plan.title) · \(record.minutes) min")
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.inkSecondary)
                }
                .onAppear { if celebrates, !reduceMotion { appeared = true } }
            }

            BrandGlassGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: min(chipMinimum, 320)), spacing: BrandMetrics.s3)],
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
