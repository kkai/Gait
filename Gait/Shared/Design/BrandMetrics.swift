import SwiftUI

/// Spacing, radii and stroke widths, on a 4pt scale.
///
/// Before this existed every one of these was a literal at its use site, which
/// is why the app had a 300x300 ring, a 150pt card, a 240pt chart and bare
/// `.padding()` in twenty places with nothing relating them.
enum BrandMetrics {

    // MARK: - Spacing

    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 24
    static let s6: CGFloat = 32
    static let s7: CGFloat = 48

    // MARK: - Radii

    /// All continuous. The one rounded container the app had used
    /// `cornerRadius: 20, style: .continuous`, which is worth keeping.
    static let radiusSmall: CGFloat = 12
    static let radiusCard: CGFloat = 20
    static let radiusHero: CGFloat = 28

    // MARK: - Strokes

    static let hairline: CGFloat = 0.5
    /// The goal arc's band when stroked, which is the Pro treatment.
    static let arcStroke: CGFloat = 18

    // MARK: - Glass

    /// Spacing for `GlassEffectContainer`.
    ///
    /// Load-bearing, and counterintuitive: this value is the distance at which
    /// neighbouring glass shapes *merge*. It must stay **below** the layout
    /// spacing it sits inside, or cards laid out `s4` apart fuse into a single
    /// blob.
    static let glassMerge: CGFloat = 8

    // MARK: - Layout

    /// Content is centred and capped on wide screens. Both targets build for
    /// iPad in every orientation, and a full-bleed gradient behind an
    /// uncapped column reads as a phone app stretched to 13 inches.
    static let contentMaxWidth: CGFloat = 560
}
