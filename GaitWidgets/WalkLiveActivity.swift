import ActivityKit
import SwiftUI
import WidgetKit

/// A guided walk on the Lock Screen and in the Dynamic Island.
///
/// Built for a suspended app: the clock, the countdown and the position on
/// the phase bar are all timer views drawn from the walk's start, so they
/// keep moving without a single update. Only the step count waits for the app.
struct WalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WalkActivityAttributes.self) { context in
            WalkLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(BrandPalette.opaqueCardFill)
                .activitySystemActionForegroundColor(BrandPalette.mark)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.plan.title, systemImage: "figure.walk")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandPalette.mark)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    remaining(context)
                        .font(.caption.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        WalkTrack(attributes: context.attributes, ended: context.state.ended)
                        Text("\(context.state.steps.formatted()) steps")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: "figure.walk")
                    .foregroundStyle(BrandPalette.mark)
            } compactTrailing: {
                remaining(context)
                    .font(.caption2.monospacedDigit())
                    .frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "figure.walk")
                    .foregroundStyle(BrandPalette.mark)
            }
        }
    }

    @ViewBuilder
    private func remaining(_ context: ActivityViewContext<WalkActivityAttributes>) -> some View {
        if context.state.ended {
            Text("Done")
        } else {
            Text(timerInterval: context.attributes.start...context.attributes.end, countsDown: true)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct WalkLockScreenView: View {
    var attributes: WalkActivityAttributes
    var state: WalkActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label(attributes.plan.title, systemImage: "figure.walk")
                    .font(.headline)
                    .foregroundStyle(BrandPalette.mark)
                Spacer()
                if state.ended {
                    Text("Done")
                        .font(.headline)
                } else {
                    Text(timerInterval: attributes.start...attributes.end, countsDown: true)
                        .font(.headline.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 80, alignment: .trailing)
                }
            }

            WalkTrack(attributes: attributes, ended: state.ended)

            HStack {
                Text("\(state.steps.formatted()) steps")
                Spacer()
                if attributes.plan.kind == .intervals {
                    Text("3 min brisk · 3 min easy")
                } else {
                    Text("\(WalkPlan.briskCadence)+ steps a minute")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(16)
    }
}

/// The phase bar with the walk's position laid over it as a timer-driven
/// progress view, which the system advances on its own.
private struct WalkTrack: View {
    var attributes: WalkActivityAttributes
    var ended: Bool

    var body: some View {
        VStack(spacing: 4) {
            WalkPhaseBar(plan: attributes.plan, height: 8)
            if ended {
                ProgressView(value: 1)
                    .tint(BrandPalette.ink)
            } else {
                ProgressView(timerInterval: attributes.start...attributes.end, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(BrandPalette.ink)
            }
        }
        .accessibilityHidden(true)
    }
}
