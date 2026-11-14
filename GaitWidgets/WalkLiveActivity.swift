import ActivityKit
import SwiftUI
import WidgetKit

/// A guided walk on the Lock Screen and in the Dynamic Island.
///
/// Built for a suspended app: the clock, the countdown and the position on
/// the phase bar are all timer views drawn from the walk's start, so they
/// keep moving without a single update. Only the step count waits for the app.
///
/// Colour follows the app's rule: periwinkle for the symbol and the bars,
/// never for words. The activity's backdrop is not ours to choose (the Lock
/// Screen tints and dims it), so text stays on the system colours.
struct WalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WalkActivityAttributes.self) { context in
            WalkLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(BrandPalette.opaqueCardFill)
                .activitySystemActionForegroundColor(BrandPalette.mark)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.attributes.plan.title)
                            .foregroundStyle(.white)
                    } icon: {
                        Image(systemName: "figure.walk")
                            .foregroundStyle(BrandPalette.mark)
                    }
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    // The number the island is for, at the size the expanded
                    // view is for. A timer text claims the width of its
                    // widest value, so it is capped and pinned trailing.
                    remaining(context)
                        .font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(maxWidth: 84, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        WalkTrack(attributes: context.attributes, ended: context.state.ended)
                        Text("\(context.state.steps.formatted()) steps")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "figure.walk")
                    .foregroundStyle(BrandPalette.mark)
            } compactTrailing: {
                remaining(context)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(maxWidth: 44)
            } minimal: {
                // Sharing the island with another activity: the walk as a
                // ring that fills with the walk, the way the system timers
                // show themselves, with the walker inside it.
                if context.state.ended {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandPalette.mark)
                } else {
                    ProgressView(timerInterval: context.attributes.start...context.attributes.end,
                                 countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        Image(systemName: "figure.walk")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BrandPalette.mark)
                    }
                    .progressViewStyle(.circular)
                    .tint(BrandPalette.mark)
                }
            }
            .keylineTint(BrandPalette.mark)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Label {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(attributes.plan.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(attributes.plan.kind == .intervals
                             ? "3 min brisk · 3 min easy"
                             : "\(WalkPlan.briskCadence)+ steps a minute")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "figure.walk")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(BrandPalette.mark)
                }
                Spacer(minLength: 8)
                // The countdown is the glance: largest thing on the card.
                Group {
                    if state.ended {
                        Label("Done", systemImage: "checkmark.circle.fill")
                            .labelStyle(.titleAndIcon)
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                    } else {
                        Text(timerInterval: attributes.start...attributes.end, countsDown: true)
                            .font(.system(.title, design: .rounded).weight(.semibold).monospacedDigit())
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110, alignment: .trailing)
                    }
                }
                .foregroundStyle(.primary)
            }

            WalkTrack(attributes: attributes, ended: state.ended)

            Text("\(state.steps.formatted()) steps")
                .font(.subheadline.weight(.medium).monospacedDigit())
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
