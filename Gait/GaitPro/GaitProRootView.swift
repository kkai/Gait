// Pro-only. Compiled out of the free app entirely.
//
// Both targets synchronize this one source folder, so without this guard
// `HealthStore` and the whole GaitPro tree land in the free binary too. That is
// not merely dead weight: the free app then *links HealthKit and references its
// symbols* while having no HealthKit entitlement and no health purpose strings,
// and App Store Connect rejects the upload during processing with ITMS-90683.
// `altool --validate-app` does not catch it, so it costs a full upload round
// trip to discover.
//
// Excluding it here also makes ROADMAP.md's paywall thesis literally true: the
// free binary cannot read Health because the code is not in it.
#if GAITPRO
import SwiftUI

/// Gait Pro's shell.
///
/// Pro used to be a single screen with a two-option, icon-only segmented picker
/// switching a list for a chart. The three areas the product is actually built
/// around — today, how you walk, and history — are peers you move between often
/// rather than a drill-down, so they are tabs.
///
/// The structural difference is also the clearest free/Pro signal there is:
/// Gait is one screen with no tab bar, Pro is three tabs. It costs nothing to
/// maintain and needs no explaining.
struct GaitProRootView: View {

    /// Owned here rather than per-tab. Three tabs each constructing their own
    /// store would mean three authorization requests and three pedometer
    /// sessions for one app.
    @State private var healthStore = HealthStore()
    @State private var selection: ProTab = .initialFromLaunchArguments

    @Environment(\.scenePhase) private var scenePhase

    enum ProTab: String, Hashable {
        case today
        case mobility
        case history

        /// Lets a screenshot run open straight onto a given tab, since there is
        /// no way to tap one from the command line.
        static var initialFromLaunchArguments: ProTab {
            #if DEBUG
            if let raw = UserDefaults.standard.string(forKey: "GaitProTab"),
               let tab = ProTab(rawValue: raw) {
                return tab
            }
            #endif
            return .today
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Today", systemImage: "figure.walk.motion", value: ProTab.today) {
                ProTodayView()
            }
            Tab("Mobility", systemImage: "shoeprints.fill", value: ProTab.mobility) {
                MobilityDashboardView()
            }
            Tab("History", systemImage: "chart.bar.fill", value: ProTab.history) {
                HistoryView()
            }
        }
        .brandMinimizingTabBar()
        .environment(healthStore)
        .task {
            // Also sets `access`, which Today and Mobility read for their
            // empty states.
            await healthStore.requestAuthorization()
            healthStore.initializePodometer()
            try? await healthStore.calculateSteps()
        }
        // See the same hook in `ContentView`: the pedometer's start date is
        // fixed when it starts, so a session left open past midnight has to be
        // restarted or it keeps counting into yesterday.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await healthStore.refreshToday() }
        }
    }
}

#Preview {
    GaitProRootView()
        .environment(\.brandVariant, .pro)
}
#endif
