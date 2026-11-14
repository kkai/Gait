import SwiftUI

/// The walk's phases as one segmented bar: brisk segments solid, easy ones
/// pale, widths proportional to time.
///
/// Static on purpose. The app lays a live position over it, and the Live
/// Activity lays a `ProgressView(timerInterval:)` over it, which advances on
/// the Lock Screen without the app being awake.
struct WalkPhaseBar: View {

    var plan: WalkPlan
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let gap: CGFloat = plan.phases.count > 1 ? 2 : 0
            let usable = proxy.size.width - gap * CGFloat(plan.phases.count - 1)
            HStack(alignment: .center, spacing: gap) {
                ForEach(Array(plan.phases.enumerated()), id: \.offset) { _, phase in
                    Capsule()
                        .fill(phase.pace == .brisk ? BrandPalette.mark : BrandPalette.markGhost)
                        // Easy segments are thinner as well as paler, so the
                        // two paces differ by shape and survive Differentiate
                        // Without Color.
                        .frame(width: max(0, usable * phase.duration / max(plan.duration, 1)),
                               height: phase.pace == .brisk ? height : height / 2)
                }
            }
            .frame(height: proxy.size.height)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
