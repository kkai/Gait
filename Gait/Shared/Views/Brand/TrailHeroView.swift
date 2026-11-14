import SwiftUI
import StoreKit

/// Keys for what the goal-reached moment remembers between launches.
enum CelebrationDefaults {
    /// Start of the last day celebrated, as `timeIntervalSinceReferenceDate`.
    /// A local-calendar instant rather than a formatted date, because the
    /// ISO 8601 format styles default to GMT and would roll the day over at
    /// the wrong hour for most users.
    static let lastDayKey = "lastCelebratedDay"
    /// How many days have been celebrated, which paces the review prompt.
    static let dayCountKey = "celebratedDayCount"
    /// The goal-reached day on which to ask for a rating.
    static let reviewOnDay = 3
    /// How long the app has to be away before the trail walks in again.
    static let replayAfter: TimeInterval = 5 * 60
}

/// The count and the trail, and the two moments that belong to them: the trail
/// walking in when the app is opened, and the goal being reached.
///
/// Both apps' Today screens used to carry their own copy of this composition.
/// It is one view now because the moments need exactly one owner. Two layers
/// each reacting to "goal reached" is how an app ends up buzzing twice.
///
/// What is drawn is `displayedCount`, not the store's count. Opening the app
/// animates it up from zero; later pedometer updates ease it along.
struct TrailHeroView<Accessory: View>: View {

    var stepCount: Int
    var goal: Int
    /// Shown under the numeral while the count is zero. The free app has three
    /// different reasons for an empty trail, so the caller words it.
    var emptySubtitle: String
    /// Bumped by the caller to walk the trail in again, which is what pull to
    /// refresh is for on a screen whose number is already live. The value
    /// itself means nothing; only a change does.
    var replay: Int = 0
    /// Anything the caller needs under the subtitle, such as the free app's
    /// Open Settings button.
    @ViewBuilder var accessory: Accessory

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview

    @State private var displayedCount: Double = 0
    @State private var hasWalkedIn = false
    @State private var celebration: Double = 0
    @State private var celebrationCount = 0
    @State private var leftAt: Date?

    @AppStorage(CelebrationDefaults.lastDayKey) private var lastCelebratedDay: Double = 0
    @AppStorage(CelebrationDefaults.dayCountKey) private var celebratedDays = 0

    private var progress: Double {
        guard goal > 0 else { return 0 }
        return displayedCount / Double(goal)
    }

    /// The count sits in the trail's empty upper-left corner at normal type
    /// sizes. At accessibility sizes it would run into the prints, so it moves
    /// above instead of being allowed to clip.
    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: BrandMetrics.s4) {
                    count
                    trail
                }
            } else {
                ZStack(alignment: .topLeading) {
                    trail
                    count
                }
            }
        }
        .sensoryFeedback(.success, trigger: celebrationCount)
        .onChange(of: stepCount, initial: true) { old, new in
            countChanged(from: old, to: new)
        }
        .onChange(of: scenePhase) { _, phase in
            phaseChanged(to: phase)
        }
        .onChange(of: replay) { _, _ in
            if stepCount > 0 { replayWalkIn() }
        }
    }

    private var trail: some View {
        FootprintTrailView(progress: progress,
                           stepCount: stepCount,
                           goal: goal,
                           celebration: celebration,
                           accessibilityNote: stepCount > 0 ? nil : emptySubtitle)
            .frame(height: 200)
    }

    private var count: some View {
        VStack(alignment: .leading, spacing: 0) {
            CountingText(value: displayedCount)
                // Five digits at full size reach the third print. Sized from the
                // real count, not the displayed one, so the numeral does not
                // change size halfway through walking in.
                .font(BrandType.hero(size: stepCount >= 10_000 ? 46 : 56))
                .foregroundStyle(BrandPalette.mark)
                .accessibilityHidden(true)   // the trail announces the count
            Text(subtitle)
                .font(BrandType.metricLabel)
                .foregroundStyle(BrandPalette.inkSecondary)
                // The trail announces both numbers, and while the count is zero
                // it reads this sentence out as well (`accessibilityNote`).
                .accessibilityHidden(true)
            // Not hidden. It holds controls such as Open Settings, and hiding
            // the whole stack once left VoiceOver users with no way to reach
            // the fix, or to hear why the count was zero.
            accessory
        }
    }

    private var subtitle: String {
        guard stepCount > 0 else { return emptySubtitle }
        // Kept no longer than the line it replaces: the subtitle shares its
        // corner with the first prints, and a full sentence ran into them.
        //
        // Read off the displayed count so it cannot say "Goal reached" under a
        // numeral still walking in through the low thousands.
        return displayedCount >= Double(goal) ? "Goal reached" : "of \(goal.formatted()) steps"
    }

    // MARK: - Walking in

    private func countChanged(from old: Int, to new: Int) {
        guard new > 0 else {
            displayedCount = 0
            return
        }
        guard hasWalkedIn else {
            walkIn(to: new)
            return
        }
        // Only steps cross the line. Lowering the goal past the count changes
        // `goal`, not `stepCount`, so it never lands here and never celebrates.
        let crossed = old < goal && new >= goal

        guard let animation = BrandMotion.trailFill(reduceMotion: reduceMotion) else {
            displayedCount = Double(new)
            if crossed { celebrate() }
            return
        }
        // The moment waits for the last print to land. Started alongside the
        // fill, the wave was over before the gate had even filled in.
        withAnimation(animation) {
            displayedCount = Double(new)
        } completion: {
            if crossed { celebrate() }
        }
    }

    private func walkIn(to count: Int) {
        hasWalkedIn = true
        let target = Double(count)
        let fraction = goal > 0 ? target / Double(goal) : 0

        guard let animation = BrandMotion.walkIn(progress: fraction, reduceMotion: reduceMotion) else {
            displayedCount = target
            celebrateIfReached()
            return
        }
        withAnimation(animation) {
            displayedCount = target
        } completion: {
            celebrateIfReached()
        }
    }

    /// Replays the walk-in after a real absence, not after a glance at a
    /// notification, so it stays a greeting rather than becoming a delay.
    private func phaseChanged(to phase: ScenePhase) {
        switch phase {
        case .background:
            leftAt = .now
        case .active:
            defer { leftAt = nil }
            guard let leftAt,
                  Date.now.timeIntervalSince(leftAt) > CelebrationDefaults.replayAfter,
                  stepCount > 0 else { return }

            replayWalkIn()
        default:
            break
        }
    }

    /// Empties the trail and walks it in again. Shared by the return from the
    /// background and by pull to refresh.
    private func replayWalkIn() {
        hasWalkedIn = false
        var snap = Transaction()
        snap.disablesAnimations = true
        withTransaction(snap) { displayedCount = 0 }

        // The empty trail has to reach the screen before the fill starts.
        // Set in the same update, SwiftUI would animate from wherever the
        // trail already was and the reset would never be seen.
        Task {
            try? await Task.sleep(for: .milliseconds(60))
            if !hasWalkedIn { walkIn(to: stepCount) }
        }
    }

    // MARK: - Goal reached

    private func celebrateIfReached() {
        if goal > 0, stepCount >= goal { celebrate() }
    }

    private func celebrate() {
        let today = Calendar.current.startOfDay(for: .now).timeIntervalSinceReferenceDate
        if PreviewData.isEnabled {
            // A capture run celebrates once per launch and remembers nothing,
            // or the second recording of the day would have no moment in it.
            guard celebrationCount == 0 else { return }
        } else {
            guard lastCelebratedDay != today else { return }
            lastCelebratedDay = today
            celebratedDays += 1
        }
        celebrationCount += 1

        guard let animation = BrandMotion.celebrate(reduceMotion: reduceMotion) else {
            askForReviewIfDue()
            return
        }
        withAnimation(animation) {
            celebration = 1
        } completion: {
            var snap = Transaction()
            snap.disablesAnimations = true
            withTransaction(snap) { celebration = 0 }
            askForReviewIfDue()
        }
    }

    /// Once, on the third day a goal is reached: late enough that the app has
    /// earned an opinion, and at a moment the user is pleased with it. A
    /// finished guided walk may have asked first; see `ReviewPacing`.
    private func askForReviewIfDue() {
        guard celebratedDays == CelebrationDefaults.reviewOnDay, !PreviewData.isEnabled,
              !ReviewPacing.hasAsked else { return }
        ReviewPacing.markAsked()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            requestReview()
        }
    }
}

extension TrailHeroView where Accessory == EmptyView {
    init(stepCount: Int, goal: Int, emptySubtitle: String, replay: Int = 0) {
        self.init(stepCount: stepCount, goal: goal, emptySubtitle: emptySubtitle, replay: replay) { EmptyView() }
    }
}

#Preview("Hero, free") {
    ZStack {
        SkyBackgroundView()
        TrailHeroView(stepCount: 7_412, goal: 10_000, emptySubtitle: "")
            .padding()
    }
}

#Preview("Hero, Pro, goal reached") {
    ZStack {
        SkyBackgroundView()
        TrailHeroView(stepCount: 11_260, goal: 10_000, emptySubtitle: "")
            .padding()
    }
    .environment(\.brandVariant, .pro)
    .preferredColorScheme(.dark)
}
