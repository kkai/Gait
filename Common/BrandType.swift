import SwiftUI

/// SF Rounded for numerals and headings, default SF for body.
///
/// Rounded is not decoration here: it matches the soft geometry of the icon's
/// soles and the lowercase "pro" wordmark closely enough that licensing a
/// custom face would be cost without benefit. Everything is built from
/// `.system(...)`, so Dynamic Type still scales all of it.
enum BrandType {

    /// The step count itself.
    ///
    /// Monospaced digits so a live-updating number does not jitter as it
    /// changes width; pair it with `.contentTransition(.numericText())` at the
    /// call site so it rolls rather than pops.
    static func hero(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
    }

    /// Screen titles. Note the app currently fakes these with an inline
    /// `Text(...).font(.largeTitle)` rather than a navigation title.
    static let display = Font.system(.largeTitle, design: .rounded).weight(.bold)

    static let sectionTitle = Font.system(.headline, design: .rounded)

    /// Metric readouts. Monospaced for the same reason as `hero` — the old code
    /// applied `.monospacedDigit()` to Pro's metrics and not the free app's,
    /// which is the kind of drift a token set exists to stop.
    static let metricValue = Font.system(.title3, design: .rounded).monospacedDigit()

    static let metricLabel = Font.subheadline
    static let caption = Font.caption
}
