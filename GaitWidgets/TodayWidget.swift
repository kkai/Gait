import WidgetKit
import SwiftUI

/// Today's trail on the Home Screen, and the count on the Lock Screen. In
/// both apps; Gait Pro's draws the stroked trail its icon uses.
struct TodayWidget: Widget {
    let kind = "GaitToday"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StepProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Today's steps as a trail of footprints toward your goal.")
        .supportedFamilies([.systemSmall, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

struct TodayWidgetView: View {
    var entry: StepEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            // "7,412 / 10K", the shortest form that still says both numbers.
            Label("\(entry.steps.formatted()) / \(entry.goal.formatted(.number.notation(.compactName)))",
                  systemImage: "shoeprints.fill")
                .containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            Gauge(value: min(entry.progress, 1)) {
                Image(systemName: "shoeprints.fill")
            } currentValueLabel: {
                Text(entry.steps.formatted(.number.notation(.compactName)))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .accessibilityLabel("Steps today")
            .accessibilityValue("\(entry.steps.formatted()) of \(entry.goal.formatted())")
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("\(entry.steps.formatted()) steps", systemImage: "shoeprints.fill")
                    .font(.headline)
                    .widgetAccentable()
                Gauge(value: min(entry.progress, 1)) {
                    EmptyView()
                }
                .gaugeStyle(.accessoryLinearCapacity)
                Text(entry.steps >= entry.goal ? "Goal reached" : "of \(entry.goal.formatted())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .containerBackground(.clear, for: .widget)
        default:
            smallTrail
                .containerBackground(BrandPalette.sky, for: .widget)
        }
    }

    /// The app's hero in miniature: the count in the upper left, the trail
    /// climbing along the bottom to the goal arc. Centred, the trail left the
    /// lower third of the widget empty.
    private var smallTrail: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.steps.formatted())
                    .font(BrandType.hero(size: entry.steps >= 10_000 ? 26 : 30))
                    .foregroundStyle(BrandPalette.mark)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(entry.steps >= entry.goal ? "Goal reached" : "of \(entry.goal.formatted())")
                    .font(BrandType.caption)
                    .foregroundStyle(BrandPalette.inkSecondary)
            }
            // The trail announces both numbers; reading them twice is noise.
            .accessibilityHidden(true)

            Spacer(minLength: 0)

            FootprintTrailView(progress: entry.progress, stepCount: entry.steps, goal: entry.goal)
                .frame(maxWidth: .infinity)
                .frame(height: 78)
        }
    }
}

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    StepEntry.sample
}

#Preview(as: .accessoryRectangular) {
    TodayWidget()
} timeline: {
    StepEntry.sample
}
