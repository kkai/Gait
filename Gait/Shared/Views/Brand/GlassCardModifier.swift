import SwiftUI

/// The floating layer: cards and controls that sit above the sky.
///
/// Two rules this encodes so call sites do not have to remember them:
///
/// 1. **Glass does not honour Reduce Transparency on its own.** `.glassEffect`
///    stays translucent when the setting is on, so the fallback to an opaque
///    fill has to be written by hand. Anything that reaches for glass without
///    going through here will quietly fail that setting.
/// 2. **Text on glass uses the system colours, never brand colours.** SwiftUI's
///    vibrancy guarantees `.primary` and `.secondary` stay legible against
///    whatever the glass happens to be sampling. It guarantees nothing about
///    periwinkle, which is only 3.4:1 on the pale end of the sky to begin with.
///
/// It is also the single place Liquid Glass is reached for, which is what makes
/// the apps shippable below iOS 26 at all: one availability branch here covers
/// every card in both apps.
private struct GlassCardModifier: ViewModifier {
    var radius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency {
            content.background(BrandPalette.opaqueCardFill, in: shape)
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            // The closest pre-26 equivalent. It blurs what is behind it without
            // refracting, so cards read as floating but flatter — acceptable,
            // and the sky's arc and glow were added to give glass something to
            // bend, which this simply ignores.
            content.background(.ultraThinMaterial, in: shape)
        }
    }
}

extension View {
    /// A card on the floating layer.
    func brandCard(radius: CGFloat = BrandMetrics.radiusCard) -> some View {
        modifier(GlassCardModifier(radius: radius))
    }
}
