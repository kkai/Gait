// Pro-only. Compiled out of the free app entirely. See the note at the top of
// `MobilityStore.swift` for why every file under GaitPro/ carries this guard.
#if GAITPRO
import SwiftUI

/// What Gait Pro will read from Health, said before the system sheet asks.
///
/// The system sheet lists nine switches with Apple's type names and no
/// context, and it is the only chance the app gets: a read refused there
/// stays invisible to the app forever (see `HealthAccess`). It used to
/// appear the moment Gait Pro first opened. This page comes first and says
/// what is read, why, that nothing is written, and that nothing leaves the
/// device; Continue then opens the sheet.
struct HealthPrimerView: View {

    var onContinue: () -> Void
    var onNotNow: () -> Void

    var body: some View {
        ZStack {
            SkyBackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: BrandMetrics.s5) {
                    Image(systemName: "shoeprints.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(BrandPalette.mark)
                        .accessibilityHidden(true)
                        .padding(.top, BrandMetrics.s6)

                    Text("Gait Pro reads from Health")
                        .font(BrandType.display)
                        .foregroundStyle(BrandPalette.ink)
                        .accessibilityAddTraits(.isHeader)

                    VStack(alignment: .leading, spacing: BrandMetrics.s4) {
                        point("chart.bar.fill",
                              title: "Your daily steps",
                              detail: "For your history, goal days and streak.")
                        point("figure.walk",
                              title: "Eight walking measurements",
                              detail: measurementList + ". Apple computes them; Gait Pro shows how they change.")
                        point("pencil.slash",
                              title: "Reads only",
                              detail: "Gait Pro never writes anything to Health.")
                        point("iphone",
                              title: "Stays on this device",
                              detail: "No account, no cloud, no analytics.")
                    }
                    .padding(BrandMetrics.s4)
                    .brandCard()

                    Text("On the next screen, Health asks which of these to allow. You can change it later in \(HealthAccess.settingsPath).")
                        .font(BrandType.metricLabel)
                        .foregroundStyle(BrandPalette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, BrandMetrics.s5)
                .padding(.bottom, BrandMetrics.s5)
                .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: BrandMetrics.s2) {
                Button(action: onContinue) {
                    Text("Continue")
                        .font(BrandType.metricLabel.weight(.semibold))
                        .padding(.vertical, BrandMetrics.s2)
                        .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .tint(BrandPalette.mark)

                Button("Not Now", action: onNotNow)
                    .font(BrandType.metricLabel)
                    .foregroundStyle(BrandPalette.ink)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, BrandMetrics.s5)
            .padding(.top, BrandMetrics.s3)
            .frame(maxWidth: BrandMetrics.contentMaxWidth)
        }
        .environment(\.brandVariant, .pro)
    }

    /// "Walking speed, step length, … and stair descent speed": the card
    /// titles, lowercased after the first so the list reads as a sentence.
    private var measurementList: String {
        let list = MobilityMetric.allCases.map { $0.title.lowercased() }.formatted(.list(type: .and))
        return list.prefix(1).uppercased() + list.dropFirst()
    }

    private func point(_ symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s3) {
            Image(systemName: symbol)
                .foregroundStyle(BrandPalette.mark)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandType.sectionTitle)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(BrandType.metricLabel)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    HealthPrimerView(onContinue: {}, onNotNow: {})
}
#endif
