import SwiftUI
import UIKit

/// Every other place Liquid Glass is reached for, behind one availability
/// branch each.
///
/// The apps deploy to iOS 18 but the design was drawn against iOS 26, so each
/// of these has a pre-26 equivalent that keeps the shape of the design without
/// pretending to be glass. Concentrating them here means a call site never
/// writes `#available`, and the pre-26 appearance can be changed in one place.
///
/// `brandCard()` in `GlassCardModifier` covers the cards; this covers controls,
/// chrome and grouping.
extension View {

    /// The one prominent action on a screen.
    @ViewBuilder
    func brandProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }

    /// The prominent action filled with periwinkle, with a label that stays
    /// legible on it.
    ///
    /// The prominent styles draw a white label. That is 4.3:1 on light
    /// periwinkle but only 2.3:1 on the dusk periwinkle dark mode uses, so in
    /// dark mode the label turns deep navy instead (7.8:1). Use this rather
    /// than `brandProminentButton().tint(BrandPalette.mark)`.
    func brandMarkProminentButton() -> some View {
        brandProminentButton()
            .tint(BrandPalette.mark)
            .foregroundStyle(Self.onMark)
    }

    /// Text and symbols drawn on a periwinkle fill.
    private static var onMark: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0x0E / 255, green: 0x16 / 255, blue: 0x33 / 255, alpha: 1)
                : .white
        })
    }

    /// The destructive action on a screen that also has a prominent one, such
    /// as ending a walk.
    ///
    /// Secondary glass with a red label, as the system draws a destructive
    /// button: the role is said by colour *and* by the words, and the button
    /// stays quieter than the screen's primary action. `.glass` does not turn
    /// a `.destructive` role red by itself, which is why the tint is explicit.
    func brandDestructiveButton() -> some View {
        brandButton()
            .tint(.red)
    }

    /// Secondary actions.
    @ViewBuilder
    func brandButton() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }

    /// Lets the sky show through the navigation bar instead of a material strip.
    ///
    /// `toolbarBackgroundVisibility` is 26-only; `toolbarBackground(.hidden:for:)`
    /// is its iOS 16 predecessor and does the same job here.
    @ViewBuilder
    func brandClearNavigationBar() -> some View {
        if #available(iOS 26.0, *) {
            toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        } else {
            toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    /// Shrinks the tab bar out of the way on scroll. Pure enhancement, so below
    /// iOS 26 it simply does not happen.
    @ViewBuilder
    func brandMinimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

/// Groups neighbouring glass shapes so they read as one pane of material.
///
/// Below iOS 26 there is nothing to group and the content passes straight
/// through, which is why call sites can wrap unconditionally.
///
/// Note the spacing default: it is the distance at which sibling shapes
/// **merge**, so it must stay under the layout spacing around them or cards
/// fuse into a blob.
struct BrandGlassGroup<Content: View>: View {

    var spacing: CGFloat = BrandMetrics.glassMerge
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
