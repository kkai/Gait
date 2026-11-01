import SwiftUI

/// The day's progress, drawn as a trail of shoe prints walking an arc.
///
/// This replaces the plain stroked ring both apps used to show. The arc keeps it
/// readable as progress — a path that fills toward an end is a progress bar in
/// different clothes — while the prints make it unmistakably this app rather
/// than one more Activity-ring lookalike.
///
/// Free fills its prints; Pro outlines the ones not yet earned, matching the
/// filled-versus-stroked split the two app icons already draw. Earned and
/// unearned therefore differ by *shape treatment* and not by hue, which is also
/// what carries the trail through Differentiate Without Color.
///
/// Deliberately drawn with `Canvas`: one interpolated animation over `progress`
/// beats two dozen hand-staggered per-child ones, the same renderer will scale
/// to a long history strip later, and `Canvas` is opaque to VoiceOver anyway —
/// which costs nothing here, because a component standing in for a progress
/// indicator has to carry an explicit accessibility element regardless.
struct FootprintTrailView: View, Animatable {

    /// Fraction of the goal walked. Values above 1 are clamped by the layout.
    var progress: Double
    var stepCount: Int
    var goal: Int
    var geometry = TrailGeometry()

    /// The goal-reached moment, 0 to 1. A wave runs up the prints and the gate
    /// swells and settles. 0 and 1 draw identically, so the owner can reset it
    /// without a visible jump.
    var celebration: Double = 0

    /// Read after the numbers, for the sentence that explains an empty trail
    /// ("Gait needs Motion & Fitness access…"), which is otherwise only text.
    var accessibilityNote: String? = nil

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(progress, celebration) }
        set {
            progress = newValue.first
            celebration = newValue.second
        }
    }

    @Environment(\.brandVariant) private var brand
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            let layout = FootprintTrailLayout(geometry: geometry).fitted(to: size)
            draw(track: layout, in: &context, size: size)
            draw(prints: layout, in: &context, size: size)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Daily step goal"))
        .accessibilityValue(Text(accessibilityValue))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var accessibilityValue: String {
        let percent = Int((min(max(progress, 0), 1) * 100).rounded())
        let numbers = "\(stepCount.formatted()) of \(goal.formatted()) steps, \(percent) percent"
        guard let accessibilityNote, !accessibilityNote.isEmpty else { return numbers }
        return "\(numbers). \(accessibilityNote)"
    }

    // MARK: - Drawing

    /// The goal marker at the end of the trail.
    ///
    /// There is deliberately no track drawn under the prints. An earlier version
    /// laid a faint band along the arc; it made the prints look small inside it,
    /// and the icon has no such band — the unearned prints already show where
    /// the path goes, which is the same job done with one fewer element.
    private func draw(track layout: FootprintTrailLayout,
                      in context: inout GraphicsContext,
                      size: CGSize) {
        let track = layout.track(in: size)
        let printSize = layout.printSize(in: size)

        // The goal: the icon's arc, standing across the end of the trail like a
        // gate. It is the one place the icon's curved band earns a job rather
        // than being decoration, and it fills in only once the day is done.
        let end = track.point(at: 1)
        let heading = track.heading(at: 1)
        // Zero at both ends and largest halfway, so a bouncy spring overshooting
        // 1 turns into a small settle rather than a gate left the wrong size.
        let swell = 1 + 0.9 * celebration * (1 - celebration)
        let reach = printSize.width * 0.95 * swell
        var gate = Path()
        gate.addArc(center: end,
                    radius: reach,
                    startAngle: .radians(heading - 0.95),
                    endAngle: .radians(heading + 0.95),
                    clockwise: false)
        let reached = progress >= 1
        context.stroke(gate,
                       with: .color(BrandPalette.mark.opacity(reached ? 1 : 0.30)),
                       style: StrokeStyle(lineWidth: printSize.height * (reached ? 0.85 : 0.55) * swell,
                                          lineCap: .round))
    }

    private func draw(prints layout: FootprintTrailLayout,
                      in context: inout GraphicsContext,
                      size: CGSize) {
        let printSize = layout.printSize(in: size)
        let box = CGRect(x: -printSize.width / 2, y: -printSize.height / 2,
                         width: printSize.width, height: printSize.height)
        // Thin enough to read as an outline at hero scale, but floored so it
        // does not disappear at complication scale.
        let outline = max(0.75, printSize.height * 0.10)

        let placements = layout.placements(progress: progress, in: size)
        // The crest starts before the first print and ends past the last, which
        // is what makes `celebration` 0 and 1 both draw an undisturbed trail.
        let crest = celebration * 1.5 - 0.25

        for placement in placements {
            let glyph = FootprintShape(side: placement.side).path(in: box)
            let along = (Double(placement.id) + 0.5) / Double(max(placements.count, 1))
            let lift = max(0, 1 - abs(along - crest) / 0.2)

            context.drawLayer { layer in
                layer.translateBy(x: placement.position.x, y: placement.position.y)
                layer.rotate(by: .radians(placement.angle))
                if lift > 0 {
                    layer.scaleBy(x: 1 + 0.30 * lift, y: 1 + 0.30 * lift)
                }

                if placement.completion <= 0 {
                    strokeOrGhost(glyph, in: &layer, outline: outline)
                    return
                }

                // The leading print arrives rather than appearing: it grows the
                // last sliver of the way in and fades up over its own ghost.
                if placement.completion < 1 {
                    strokeOrGhost(glyph, in: &layer, outline: outline)
                    layer.opacity = placement.completion
                    let scale = 0.88 + 0.12 * placement.completion
                    layer.scaleBy(x: scale, y: scale)
                }

                layer.fill(glyph, with: .color(BrandPalette.mark))
            }
        }
    }

    /// How an unearned print looks: filled and faint in the free app, outlined
    /// in Pro. Outlined is also the Differentiate Without Color answer in both,
    /// since it separates earned from unearned by treatment rather than tint.
    private func strokeOrGhost(_ glyph: Path,
                               in context: inout GraphicsContext,
                               outline: CGFloat) {
        if brand.isFilled && !differentiateWithoutColor {
            context.fill(glyph, with: .color(BrandPalette.markGhost))
        } else {
            context.stroke(glyph,
                           with: .color(BrandPalette.mark.opacity(0.45)),
                           lineWidth: outline)
        }
    }
}

// MARK: - Previews

private struct TrailPreview: View {
    var progress: Double
    var variant: BrandVariant

    var body: some View {
        FootprintTrailView(progress: progress,
                           stepCount: Int(10_000 * progress),
                           goal: 10_000)
            .environment(\.brandVariant, variant)
            .frame(width: 300, height: 300)
    }
}

#Preview("Trail, free") {
    ZStack {
        SkyBackgroundView()
        VStack(spacing: 20) {
            TrailPreview(progress: 0.62, variant: .free)
            TrailPreview(progress: 1.0, variant: .free)
        }
    }
}

#Preview("Trail, Pro") {
    ZStack {
        SkyBackgroundView()
        VStack(spacing: 20) {
            TrailPreview(progress: 0.62, variant: .pro)
            TrailPreview(progress: 1.0, variant: .pro)
        }
    }
    .preferredColorScheme(.dark)
}
