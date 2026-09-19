import SwiftUI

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
