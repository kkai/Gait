import SwiftUI

/// Semantic colour roles, layered over the generated asset-catalog symbols.
///
/// The values live in `Common/Palette.xcassets/Brand/` because the catalog is the only
/// mechanism that declares light and dark variants declaratively, and the
/// project already generates type-safe Swift symbols from it. This enum names
/// the *roles* and holds the one thing a catalog cannot express: gradients.
///
/// Light values are sampled from the app icons. Dark values are a dusk scheme,
/// invented because the icons ship no dark variant, kept in the same periwinkle
/// hue family at lower luminance.
enum BrandPalette {

    // MARK: - Field

    /// The sky. A straight vertical gradient, as in the icons.
    static var sky: LinearGradient {
        LinearGradient(colors: [.brandSkyTop, .brandSkyBottom],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: - Marks

    /// Footprints, the goal arc, chart bars, large numerals.
    ///
    /// **Graphics and large text only.** Measured against `brandSkyBottom` this
    /// is 3.40:1 — which passes WCAG AA for graphics and large text (3:1) and
    /// *fails* for body copy (4.5:1). Body text uses `ink` / `inkSecondary`
    /// instead, and text sitting on glass uses the system `.primary` /
    /// `.secondary`, whose vibrancy is guaranteed legible in a way a brand
    /// colour's never is.
    static let mark = Color.brandPeriwinkle

    /// Footprints not yet earned. The free variant fills them at low opacity;
    /// Pro strokes their outline instead, so earned versus unearned differs by
    /// shape treatment rather than by hue — which is also what makes the trail
    /// survive Differentiate Without Color.
    static let markGhost = Color.brandTrailGhost

    // MARK: - Text

    /// Primary text on the sky. 9.8:1 in light mode.
    static let ink = Color.brandInk
    /// Secondary text, quiet labels. 6.0:1 in light mode.
    static let inkSecondary = Color.brandInkSecondary

    // MARK: - Surfaces

    /// What a glass card becomes under Reduce Transparency.
    ///
    /// `.glassEffect` does not go opaque by itself when that setting is on, so
    /// this substitution is manual. See `GlassCardModifier`.
    static let opaqueCardFill = Color.brandCardOpaque

    // MARK: - Charts

    /// Bars at or above goal.
    static let chartBar = Color.brandChartBar
    /// Bars below goal. Replaces the `Color.gray` the charts used to reach for.
    static let chartBarMuted = Color.brandChartBarMuted
}
