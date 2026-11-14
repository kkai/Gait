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
/// strip, the goal calendar, the history charts and the widgets all read.
///
/// The editable goal is the free/Pro line here: Gait offers presets, Pro lets
/// you name any number. It used to be a bare stepper in 500s, which took
/// sixteen taps to get from 10,000 to 18,000 and gave no hint of what a
/// sensible number was. Now there are common goals one tap away, a slider for
/// everything between, an exact field, and your own recent average to aim from.
struct GoalSettingsView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(HealthStore.self) private var healthStore
    @AppStorage(GoalDefaults.key, store: .gaitShared) private var dailyStepGoal = GoalDefaults.defaultGoal

    @State private var exactText = ""
    @AppStorage(WeeklyNote.enabledKey) private var weeklyNoteEnabled = false
    @FocusState private var exactFieldFocused: Bool

    private static let presets = [5_000, 7_500, 10_000, 12_500, 15_000]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    readout
                    slider
                    presets
                } header: {
                    Text("Daily step goal")
                } footer: {
                    if let average = recentAverage {
                        Text("Over the last 30 days you walked \(average.formatted()) steps a day on average.")
                    }
                }

                if let suggestion {
                    Section {
                        Button {
                            setGoal(suggestion)
                        } label: {
                            LabeledContent("A little above your average") {
                                Text("\(suggestion.formatted()) steps")
                                    .monospacedDigit()
                            }
                        }
                        .disabled(suggestion == dailyStepGoal)
                    }
                }

                Section {
                    TextField("Steps", text: $exactText)
                        .keyboardType(.numberPad)
                        .focused($exactFieldFocused)
                        .monospacedDigit()
                        .onSubmit(commitExact)
                } header: {
                    Text("Exact number")
                } footer: {
                    Text("Between \(GoalDefaults.range.lowerBound.formatted()) and \(GoalDefaults.range.upperBound.formatted()) steps.")
                }

                Section {
                    Toggle("Weekly note", isOn: $weeklyNoteEnabled)
                } footer: {
                    Text("A reminder on Sunday evening to look at how your walking compares with your usual. "
                         + "It never shows a measurement on the Lock Screen.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        commitExact()
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Set Goal") {
                        commitExact()
                        exactFieldFocused = false
                    }
                }
            }
            .onAppear { exactText = String(dailyStepGoal) }
            .task {
                if weeklyNoteEnabled, !(await WeeklyNote.isDeliverable()) { weeklyNoteEnabled = false }
            }
            .onChange(of: dailyStepGoal) { _, goal in
                if !exactFieldFocused { exactText = String(goal) }
                WidgetBridge.reload()
            }
            .onChange(of: exactFieldFocused) { _, focused in
                if !focused { commitExact() }
            }
            .sensoryFeedback(.selection, trigger: dailyStepGoal)
            .onChange(of: weeklyNoteEnabled) { _, enabled in
                Task {
                    // Refused permission turns the switch back off rather
                    // than leaving it on for a note that cannot arrive.
                    let scheduled = await WeeklyNote.apply(enabled: enabled)
                    if enabled && !scheduled { weeklyNoteEnabled = false }
                }
            }
        }
    }

    // MARK: - Pieces

    private var readout: some View {
        HStack(alignment: .firstTextBaseline, spacing: BrandMetrics.s2) {
            Text(dailyStepGoal.formatted())
                .font(BrandType.hero(size: 44))
                .foregroundStyle(BrandPalette.mark)
                .contentTransition(.numericText(value: Double(dailyStepGoal)))
                .animation(.snappy, value: dailyStepGoal)
            Text("steps a day")
                .font(BrandType.metricLabel)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// In 500s across the whole range. Bound through a `Double` because that is
    /// what `Slider` takes; the goal itself stays an `Int`.
    ///
    /// Rounded here rather than with `step:`, which on iOS 26 draws a tick
    /// for each of the 98 stops and turns the track into a dotted line.
    private var slider: some View {
        Slider(value: Binding(get: { Double(dailyStepGoal) },
                              set: { setGoal(Int(($0 / Double(GoalDefaults.step)).rounded()) * GoalDefaults.step) }),
               in: Double(GoalDefaults.range.lowerBound)...Double(GoalDefaults.range.upperBound)) {
            Text("Daily step goal")
        } minimumValueLabel: {
            Text(GoalDefaults.range.lowerBound.formatted(.number.notation(.compactName)))
        } maximumValueLabel: {
            Text(GoalDefaults.range.upperBound.formatted(.number.notation(.compactName)))
        }
        .tint(BrandPalette.mark)
        .accessibilityValue("\(dailyStepGoal.formatted()) steps")
    }

    private var presets: some View {
        HStack(spacing: BrandMetrics.s2) {
            ForEach(Self.presets, id: \.self) { preset in
                let selected = preset == dailyStepGoal
                Button {
                    setGoal(preset)
                } label: {
                    // One fraction digit, or 12,500 reads as "12K".
                    Text(preset.formatted(.number.notation(.compactName).precision(.fractionLength(0...1))))
                        .font(BrandType.metricLabel.monospacedDigit())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, BrandMetrics.s2)
                        .background(selected ? BrandPalette.mark.opacity(0.18) : Color.secondary.opacity(0.1),
                                    in: .capsule)
                        .overlay {
                            if selected { Capsule().strokeBorder(BrandPalette.mark, lineWidth: 1.5) }
                        }
                }
                // Not the default style: inside a Form row, default buttons
                // all fire on one tap anywhere in the row.
                .buttonStyle(.plain)
                .accessibilityLabel("\(preset.formatted()) step goal")
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
    }

    // MARK: - Numbers

    /// The average of the last 30 complete days that had steps. Today is left
    /// out because it is not over, and days with none because a phone left in
    /// a drawer says nothing about a goal.
    private var recentAverage: Int? {
        let days = healthStore.dailyTotals.days(31).dropLast().map(\.count).filter { $0 > 0 }
        guard days.count >= 7 else { return nil }
        return days.reduce(0, +) / days.count
    }

    /// Ten percent over the average, rounded to the slider's 500s.
    private var suggestion: Int? {
        guard let recentAverage else { return nil }
        let raw = Double(recentAverage) * 1.1
        let rounded = Int((raw / Double(GoalDefaults.step)).rounded()) * GoalDefaults.step
        return min(max(rounded, GoalDefaults.range.lowerBound), GoalDefaults.range.upperBound)
    }

    private func setGoal(_ goal: Int) {
        dailyStepGoal = min(max(goal, GoalDefaults.range.lowerBound), GoalDefaults.range.upperBound)
    }

    /// Takes whatever was typed, clamped to the range. Anything that is not a
    /// number puts the field back to the current goal.
    private func commitExact() {
        let digits = exactText.filter(\.isNumber)
        if let value = Int(digits), value > 0 {
            setGoal(value)
        }
        exactText = String(dailyStepGoal)
    }
}

#Preview {
    GoalSettingsView()
        .environment(HealthStore())
}
#endif
