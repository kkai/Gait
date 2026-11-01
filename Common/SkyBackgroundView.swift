import SwiftUI

/// The field both apps sit on: the icon's sky, with enough structure that glass
/// has something to refract.
///
/// That second part is not decoration. `.glassEffect(.regular, ...)` works by
/// bending what is behind it, and the icon's gradient runs from `#A3E7FC` to
/// `#D9E7FE` — nearly uniform, and very light. Glass over a flat pale field
/// produces almost no visible refraction and the cards simply vanish. The fix
/// is to give the background a gradient of its own to bend, not to outline the
/// cards; Apple's guidance is explicit against putting borders on glass.
///
/// Everything here is static. There is nothing for Reduce Motion to switch off
/// and nothing redraws while the user is reading.
struct SkyBackgroundView: View {

    var body: some View {
        ZStack {
            BrandPalette.sky

            // A wide, very soft pool of light. Centred slightly above the
            // middle because the hero sits above centre once the safe area and
            // any header are accounted for, and light that lands on the
            // geometric centre reads half a screen low.
            GeometryReader { proxy in
                RadialGradient(
                    colors: [BrandPalette.mark.opacity(0.14), .clear],
                    center: UnitPoint(x: 0.5, y: 0.38),
                    startRadius: 0,
                    endRadius: max(proxy.size.width, proxy.size.height) * 0.72
                )
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

#Preview("Sky") {
    SkyBackgroundView()
}

#Preview("Sky, dark") {
    SkyBackgroundView()
        .preferredColorScheme(.dark)
}
