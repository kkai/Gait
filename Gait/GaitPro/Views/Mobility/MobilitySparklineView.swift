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

/// Thirty days of one metric, at a glance.
///
/// Drawn against the series' own range rather than zero, because these metrics
/// barely move in absolute terms: walking speed lives around 1.3 m/s and a
/// zero-based axis would flatten every one of them into the same straight line.
///
/// The band behind the line is the part worth arguing for. Apple publishes a
/// *minimum detectable change* for each of these metrics, and most day-to-day
/// wobble falls underneath it — Apple's own Health app draws that noise as if
/// it were signal. Shading it makes the chart say what is actually known.
struct MobilitySparklineView: View {

    var series: MobilitySeries

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Canvas { context, size in
            guard series.samples.count > 1,
                  let bounds = series.range else { return }

            // Pad the range so a flat series does not sit on the frame edge.
            let spread = max(bounds.high - bounds.low, bounds.high * 0.02, 0.0001)
            let low = bounds.low - spread * 0.25
            let high = bounds.high + spread * 0.25

            func point(_ index: Int, _ value: Double) -> CGPoint {
                let x = size.width * Double(index) / Double(series.samples.count - 1)
                let y = size.height * (1 - (value - low) / (high - low))
                return CGPoint(x: x, y: y)
            }

            if let average = series.average, let noise = series.metric.minimumDetectableChange {
                let top = size.height * (1 - (average + noise / 2 - low) / (high - low))
                let bottom = size.height * (1 - (average - noise / 2 - low) / (high - low))
                let band = Path(CGRect(x: 0, y: top, width: size.width, height: max(1, bottom - top)))
                context.fill(band, with: .color(BrandPalette.mark.opacity(0.12)))
            }

            var line = Path()
            for (index, sample) in series.samples.enumerated() {
                let position = point(index, sample.value)
                index == 0 ? line.move(to: position) : line.addLine(to: position)
            }
            context.stroke(line,
                           with: .color(BrandPalette.mark),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            if let last = series.samples.last {
                let position = point(series.samples.count - 1, last.value)
                let dot = Path(ellipseIn: CGRect(x: position.x - 3.5, y: position.y - 3.5,
                                                 width: 7, height: 7))
                context.fill(dot, with: .color(BrandPalette.mark))
            }
        }
        .accessibilityHidden(true)   // the card states the value and the trend
    }
}

extension MobilityMetric {

    /// Apple's published minimum detectable change, in this metric's HealthKit
    /// unit, from its own validation of these measurements against a pressure
    /// mat. Movement smaller than this is not distinguishable from noise.
    ///
    /// `nil` where Apple published no figure, in which case no band is drawn
    /// rather than one being invented.
    var minimumDetectableChange: Double? {
        switch self {
        case .walkingSpeed: 0.14          // m/s
        case .stepLength: 0.08            // m
        case .doubleSupport: 0.032        // fraction, about 3.2 percentage points
        case .asymmetry, .steadiness, .sixMinuteWalk, .stairAscent, .stairDescent: nil
        }
    }
}

#Preview {
    ZStack {
        SkyBackgroundView()
        VStack(spacing: 24) {
            ForEach([MobilityMetric.walkingSpeed, .stepLength, .doubleSupport]) { metric in
                MobilitySparklineView(
                    series: MobilitySeries(
                        metric: metric,
                        samples: (0..<30).map {
                            MobilitySample(date: .now.addingTimeInterval(Double($0) * 86_400),
                                           value: 1 + sin(Double($0) / 4) * 0.05)
                        })
                )
                .frame(height: 48)
            }
        }
        .padding()
    }
}
#endif
