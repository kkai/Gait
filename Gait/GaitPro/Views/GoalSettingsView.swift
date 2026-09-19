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

/// Pro-only goal editor. Writes the shared `dailyStepGoal` the trail, the week
/// strip and the history charts all read.
///
/// The editable goal is the free/Pro line here: Gait offers presets, Pro lets
/// you name any number.
struct GoalSettingsView: View {

    @Environment(\.dismiss) private var dismiss
    @AppStorage(GoalDefaults.key) private var dailyStepGoal = GoalDefaults.defaultGoal

    var body: some View {
        NavigationStack {
            Form {
                Section("Daily step goal") {
                    Stepper(value: $dailyStepGoal,
                            in: GoalDefaults.range,
                            step: GoalDefaults.step) {
                        Text("\(dailyStepGoal.formatted()) steps")
                            .monospacedDigit()
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    GoalSettingsView()
}
#endif
