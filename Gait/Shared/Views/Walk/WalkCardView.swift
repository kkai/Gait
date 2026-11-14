import SwiftUI
import UIKit

/// The start card on Today: pick a walk, start it, see the last one.
struct WalkCardView: View {

    var session: WalkSession

    @AppStorage("walkKind") private var kindRaw = WalkPlan.standard.kind.rawValue
    @AppStorage("walkIntervalRounds") private var rounds = WalkPlan.standard.length
    @AppStorage("walkBriskMinutes") private var briskMinutes = 20

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    /// Re-read on every return to the app, since Motion access is changed in
    /// Settings.
    @State private var availability = CoreMotionStore.currentAvailability

    private var kind: WalkPlan.Kind { WalkPlan.Kind(rawValue: kindRaw) ?? .intervals }

    private var plan: WalkPlan {
        switch kind {
        case .intervals: .intervals(rounds: rounds)
        case .brisk: .brisk(minutes: briskMinutes)
        }
    }

    var body: some View {
        Group {
            switch availability {
            case .counting: card
            case .needsPermission: blocked
            // An iPad or Mac without a step counter: a walk there would
            // record nothing, so there is no card to offer.
            case .unsupported: EmptyView()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { availability = CoreMotionStore.currentAvailability }
        }
    }

    /// Motion access refused: the walk would count nothing, so say why.
    private var blocked: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("Guided walk")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)
            Text("Guided walks count your steps with Motion & Fitness, which is turned off for this app.")
                .font(BrandType.metricLabel)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(BrandType.metricLabel)
            .brandButton()
            .tint(BrandPalette.mark)
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text("Guided walk")
                .font(BrandType.sectionTitle)
                .foregroundStyle(.primary)
            Text(kind == .intervals
                 ? "Three minutes brisk, three minutes easy, with a cue at every change."
                 : "One steady walk at \(WalkPlan.briskCadence) or more steps a minute.")
                .font(BrandType.metricLabel)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("Kind", selection: $kindRaw) {
                Text("Intervals").tag(WalkPlan.Kind.intervals.rawValue)
                Text("Brisk").tag(WalkPlan.Kind.brisk.rawValue)
            }
            .pickerStyle(.segmented)

            HStack(spacing: BrandMetrics.s2) {
                switch kind {
                case .intervals:
                    ForEach(WalkPlan.intervalRounds, id: \.self) { option in
                        LengthButton(title: "\(option * 6) min",
                                     isSelected: rounds == option,
                                     accessibilityLabel: "\(option) rounds, \(option * 6) minutes") {
                            rounds = option
                        }
                    }
                case .brisk:
                    ForEach(WalkPlan.briskMinutes, id: \.self) { option in
                        LengthButton(title: "\(option) min",
                                     isSelected: briskMinutes == option,
                                     accessibilityLabel: "\(option) minutes") {
                            briskMinutes = option
                        }
                    }
                }
            }

            Button {
                session.begin(plan)
            } label: {
                Label("Start \(plan.title.lowercased())", systemImage: "figure.walk")
                    .font(BrandType.metricLabel.weight(.semibold))
                    .padding(.vertical, BrandMetrics.s1)
                    .frame(maxWidth: .infinity)
            }
            .brandMarkProminentButton()

            if let last = session.lastWalk {
                Text(lastWalkLine(last))
                    .font(BrandType.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(BrandMetrics.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func lastWalkLine(_ walk: WalkRecord) -> String {
        let when = walk.start.formatted(.relative(presentation: .named))
        return "Last walk \(when): \(walk.steps.formatted()) steps, "
            + "\(walk.minutesAtCadence) min at \(WalkPlan.briskCadence)+ steps a minute."
    }
}

private struct LengthButton: View {
    var title: String
    var isSelected: Bool
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Group {
            if isSelected {
                button.brandMarkProminentButton()
            } else {
                button.brandButton()
                    .tint(BrandPalette.mark)
            }
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var button: some View {
        Button(action: action) {
            Text(title)
                .font(BrandType.metricLabel)
                .monospacedDigit()
                // Three across a phone: at accessibility sizes "30 min"
                // shrinks a little rather than breaking onto two lines.
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BrandMetrics.s1)
        }
    }
}
