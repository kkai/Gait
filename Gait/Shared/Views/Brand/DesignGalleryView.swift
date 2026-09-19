#if DEBUG
import SwiftUI

/// Every brand token and component on one screen, in both variants.
///
/// This exists instead of snapshot tests. A rebrand invalidates reference images
/// on essentially every commit, and a person is approving the look anyway — so
/// the cheap 80% is a screen that can be captured from the command line and
/// eyeballed. It is also the reason `BrandVariant` lives in the environment
/// rather than behind `#if GAITPRO`: this screen has to show the free and Pro
/// treatments side by side, which a compile-time switch could never do.
///
/// Reachable with `-GaitShowGallery 1`, or as a preview.
struct DesignGalleryView: View {

    /// The gallery is taller than any device, so screenshot runs capture it in
    /// two halves. `-GaitGalleryTail` shows the second one.
    private var showsTail: Bool {
        ProcessInfo.processInfo.arguments.contains("-GaitGalleryTail")
    }

    var body: some View {
        ZStack {
            SkyBackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: BrandMetrics.s6) {
                    header

                    if showsTail {
                        section("Trail at small sizes") {
                            smallTrails
                        }
                        section("Glass") {
                            glassCards
                        }
                        section("Palette") {
                            swatches
                        }
                        section("Type") {
                            typeScale
                        }
                    } else {
                        section("Footprint glyph") {
                            glyphs
                        }
                        section("Trail, free") {
                            trailRow(variant: .free)
                        }
                        section("Trail, Pro") {
                            trailRow(variant: .pro)
                        }
                    }
                }
                .padding(BrandMetrics.s5)
                .frame(maxWidth: BrandMetrics.contentMaxWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s1) {
            Text("Gait design system")
                .font(BrandType.display)
                .foregroundStyle(BrandPalette.ink)
            Text("Sampled from the app icons")
                .font(BrandType.metricLabel)
                .foregroundStyle(BrandPalette.inkSecondary)
        }
    }

    private func section<Content: View>(_ title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Text(title)
                .font(BrandType.sectionTitle)
                .foregroundStyle(BrandPalette.inkSecondary)
            content()
        }
    }

    private func trailRow(variant: BrandVariant) -> some View {
        VStack(spacing: BrandMetrics.s3) {
            ForEach([0.0, 0.45, 1.0], id: \.self) { progress in
                FootprintTrailView(progress: progress,
                                   stepCount: Int(10_000 * progress),
                                   goal: 10_000)
                    .environment(\.brandVariant, variant)
                    .frame(height: 140)
            }
        }
    }

    /// The widget and complication end of the range. If the trail stops reading
    /// as shoe prints here, a later widget is not cheap after all.
    private var smallTrails: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            ForEach([CGSize(width: 150, height: 70),
                     CGSize(width: 100, height: 48),
                     CGSize(width: 60, height: 60)], id: \.width) { size in
                HStack(spacing: BrandMetrics.s3) {
                    FootprintTrailView(progress: 0.62, stepCount: 6_200, goal: 10_000)
                        .frame(width: size.width, height: size.height)
                    Text("\(Int(size.width))x\(Int(size.height))")
                        .font(BrandType.caption)
                        .foregroundStyle(BrandPalette.inkSecondary)
                }
            }
        }
    }

    private var glyphs: some View {
        HStack(spacing: BrandMetrics.s5) {
            ForEach([FootprintPlacement.Side.left, .right], id: \.self) { side in
                VStack(spacing: BrandMetrics.s2) {
                    FootprintShape(side: side)
                        .fill(BrandPalette.mark)
                        .frame(width: 150, height: 150 * 0.33)
                    FootprintShape(side: side)
                        .stroke(BrandPalette.mark, lineWidth: 1.5)
                        .frame(width: 150, height: 150 * 0.33)
                }
            }
        }
    }

    private var glassCards: some View {
        BrandGlassGroup {
            HStack(spacing: BrandMetrics.s4) {
                ForEach(["Distance", "Pace", "Floors"], id: \.self) { label in
                    VStack(alignment: .leading, spacing: BrandMetrics.s1) {
                        Text(label)
                            .font(BrandType.metricLabel)
                            .foregroundStyle(.secondary)
                        Text("4.2")
                            .font(BrandType.metricValue)
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(BrandMetrics.s3)
                    .brandCard()
                }
            }
        }
    }

    private var swatches: some View {
        let entries: [(String, Color)] = [
            ("Periwinkle", BrandPalette.mark),
            ("Ghost", BrandPalette.markGhost),
            ("Ink", BrandPalette.ink),
            ("Ink secondary", BrandPalette.inkSecondary),
            ("Chart bar", BrandPalette.chartBar),
            ("Chart muted", BrandPalette.chartBarMuted),
        ]
        return VStack(spacing: BrandMetrics.s2) {
            ForEach(entries, id: \.0) { name, color in
                HStack(spacing: BrandMetrics.s3) {
                    RoundedRectangle(cornerRadius: BrandMetrics.radiusSmall, style: .continuous)
                        .fill(color)
                        .frame(width: 56, height: 32)
                    Text(name)
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.ink)
                    Spacer()
                }
            }
        }
    }

    private var typeScale: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            Text("7,412").font(BrandType.hero(size: 64)).foregroundStyle(BrandPalette.mark)
            Text("Display").font(BrandType.display).foregroundStyle(BrandPalette.ink)
            Text("Section title").font(BrandType.sectionTitle).foregroundStyle(BrandPalette.ink)
            Text("1.32 m/s").font(BrandType.metricValue).foregroundStyle(BrandPalette.ink)
            Text("Metric label").font(BrandType.metricLabel).foregroundStyle(BrandPalette.inkSecondary)
            Text("Caption").font(BrandType.caption).foregroundStyle(BrandPalette.inkSecondary)
        }
    }
}

#Preview("Gallery") {
    DesignGalleryView()
}

#Preview("Gallery, dark") {
    DesignGalleryView()
        .preferredColorScheme(.dark)
}
#endif
