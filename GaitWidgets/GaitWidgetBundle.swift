import WidgetKit
import SwiftUI

/// Both widget extensions compile this folder; `GAITPRO` decides which
/// widgets each one offers. Gait gets today's trail. Gait Pro adds its week
/// and its streak, which need the daily totals only Pro reads from Health.
/// Both get the guided walk's Live Activity.
@main
struct GaitWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        WalkLiveActivity()
        #if GAITPRO
        WeekWidget()
        GoalStreakWidget()
        #endif
    }
}
