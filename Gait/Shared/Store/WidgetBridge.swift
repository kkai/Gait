import Foundation
import WidgetKit

/// Hands the app's numbers to its widgets and asks them to redraw.
///
/// A widget cannot keep a pedometer session running, so between its own
/// refreshes it shows what the app last saw. The app writes on every reading
/// but asks WidgetKit to reload at most once a minute, except when the count
/// crosses the goal, which should show straight away.
enum WidgetBridge {

    private static var lastReload = Date.distantPast
    private static var lastCount = 0

    static func publishToday(_ count: Int) {
        SharedStore.saveToday(count)
        let goal = SharedStore.goal
        let crossedGoal = lastCount < goal && count >= goal
        lastCount = count
        if crossedGoal || Date.now.timeIntervalSince(lastReload) > 60 {
            reload()
        }
    }

    /// Gait Pro: a year of daily totals, for the week and streak widgets.
    static func publishTotals(_ totals: DailyTotals) {
        SharedStore.saveDailyTotals(totals.trimmed(keepingDays: 400))
        reload()
    }

    /// For changes the widgets must show at once, such as a new goal.
    static func reload() {
        lastReload = .now
        WidgetCenter.shared.reloadAllTimelines()
    }
}
