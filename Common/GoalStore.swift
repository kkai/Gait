//
//  GoalStore.swift
//  Gait
//
//  Single source of truth for the daily step goal, shared by the free and
//  Pro targets. The value lives in the App Group's defaults (`.gaitShared`), so
//  the widgets draw against the same goal as the app.
//
//  Free `Gait` reads this value but never exposes a way to change it, so it
//  stays at `defaultGoal`. Pro `Gait Pro` shows a settings sheet that writes it.
//

import Foundation

nonisolated enum GoalDefaults {
    /// UserDefaults key backing `@AppStorage` in the views.
    static let key = "dailyStepGoal"
    /// The default daily step goal used when the user has never set one.
    static let defaultGoal = 10000
    /// Allowed range for the Pro goal picker.
    static let range = 1000...50000
    /// Step increment for the Pro goal picker.
    static let step = 500
}
