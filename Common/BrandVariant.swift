import SwiftUI

/// Which of the two apps is rendering.
///
/// The icons already draw this distinction: Gait's arc is a filled disc, Gait
/// Pro's is the same curve as a stroked band. That filled-versus-stroked split
/// is the whole free/Pro visual system, and it has to stay *structural* rather
/// than chromatic — both targets synchronize one asset catalog, so they cannot
/// differ by colour even if we wanted them to.
enum BrandVariant: String, CaseIterable, Sendable {
    case free
    case pro

    /// Free fills its arc and its footprints. Pro strokes them, so the field
    /// shows through exactly as the Pro icon does.
    var isFilled: Bool { self == .free }

    /// Only Pro's trail encodes mobility metrics in its geometry.
    var trailShowsDiagnostics: Bool { self == .pro }

    var wordmark: String { self == .free ? "Gait" : "Gait Pro" }
}

/// The compile-time seed for `BrandVariant`.
///
/// This is deliberately the **only** `#if GAITPRO` in the design system. Every
/// file under `Gait/Gait/` compiles into both binaries, so a `#if` inside a
/// view body would mean the free and Pro builds of the same file are different
/// code — and a `#Preview` could then only ever show one of them per build.
/// Carrying the variant in the environment instead lets a single preview render
/// both trails side by side, which is exactly what the design gallery needs.
enum AppBrand {
    static var current: BrandVariant {
        #if GAITPRO
        .pro
        #else
        .free
        #endif
    }
}

extension EnvironmentValues {
    /// Defaults to the variant this binary was built as, so production code
    /// never sets it and each app is correct without ceremony. Previews and the
    /// design gallery override it.
    @Entry var brandVariant: BrandVariant = AppBrand.current
}
