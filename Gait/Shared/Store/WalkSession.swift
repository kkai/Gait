import Foundation
import CoreMotion
import Observation
import UserNotifications
#if canImport(ActivityKit)
import ActivityKit
#endif

/// One guided walk, from Start to its summary.
///
/// **The constraint that shapes this type** is that a walk happens with the
/// phone in a pocket and the app suspended. Nothing here may depend on code
/// running during the walk:
///
/// - The pace-change cues are local notifications, all scheduled at Start.
/// - The Live Activity draws its clock and phase position from timer views.
/// - The totals come from the pedometer's own record, queried from the walk's
///   start whenever the app is back, so a suspended stretch loses nothing.
/// - The walk under way is saved in `WalkLog.active`, so a walk whose app was
///   killed is finished properly on the next launch.
///
/// What only happens with the app open: the live steps-a-minute readout, the
/// haptic at each change (the view owns it, keyed on `phaseIndex`), and the
/// gentle nudge when a brisk phase sags under the line.
@Observable
final class WalkSession {

    enum Stage: Equatable {
        case idle
        case running
        case finished(WalkRecord)
    }

    private(set) var stage: Stage = .idle
    private(set) var plan: WalkPlan = .standard
    private(set) var start: Date = .now
    /// Advances once a second while the walk screen is up.
    private(set) var now: Date = .now

    private(set) var steps = 0
    private(set) var distance: Double?
    /// Steps a minute, from the pedometer's current cadence. Zero when standing.
    private(set) var cadence = 0
    /// Bumped when a brisk phase has sat under the line for a while; the view
    /// turns it into a gentle haptic.
    private(set) var nudges = 0
    /// Bumped when a walk finished in full is the one `ReviewPacing` picks.
    private(set) var reviewRequests = 0

    /// The most recent finished walk, for the start card.
    private(set) var lastWalk: WalkRecord?

    /// Whether the pace cues can reach a phone in a pocket: nil until known.
    /// Refused notifications mean cues only with the screen on, and the walk
    /// screen says so rather than promising them.
    private(set) var cuesAllowed: Bool?
    /// Whether the walk can show on the Lock Screen and in the Dynamic Island.
    private(set) var liveActivitiesAllowed = true

    /// Walks ended before this are not kept: a mis-tap, not a walk.
    static let shortestKept: TimeInterval = 60

    private let pedometer = CMPedometer()
    private var ticker: Task<Void, Never>?
    private var lastCadenceUpdate: Date?
    private var underLineSince: Date?
    private var nudgedPhase: Int?
    private var lastActivitySteps = -1
    private var lastActivityPush: Date = .distantPast
    private var isFinishing = false

    var isActive: Bool { stage != .idle }

    var end: Date { start.addingTimeInterval(plan.duration) }
    var elapsed: TimeInterval { max(0, now.timeIntervalSince(start)) }
    var phaseIndex: Int? { plan.phaseIndex(at: elapsed) }
    var phase: WalkPlan.Phase? { plan.phase(at: elapsed) }
    var phaseEnd: Date { start.addingTimeInterval(phase?.end ?? plan.duration) }
    var progress: Double { plan.duration > 0 ? min(1, elapsed / plan.duration) : 0 }

    init() {
        lastWalk = WalkLog.latest
    }

    // MARK: - Start

    func begin(_ plan: WalkPlan) {
        guard stage != .running else { return }
        self.plan = plan
        start = .now
        now = start
        steps = 0
        distance = nil
        cadence = 0
        nudges = 0
        underLineSince = nil
        nudgedPhase = nil
        stage = .running

        WalkLog.active = WalkLog.Active(plan: plan, start: start)
        startCounting()
        startTicking()
        let start = start
        Task {
            cuesAllowed = await scheduleCues(for: plan, from: start)
            await refreshPermissions()
            startActivity()
        }
    }

    /// Picks up a walk the app was killed or suspended during. Called on
    /// appearing and on every return to the foreground.
    func restore() {
        if PreviewData.isEnabled {
            stagePreview()
            return
        }
        lastWalk = WalkLog.latest
        // A walk asked for from Siri, Shortcuts or Control Center, which
        // opened the app to start it.
        if WalkLog.active == nil, stage != .running, let requested = WalkIntentBridge.takePending() {
            begin(requested)
            return
        }
        guard let active = WalkLog.active else {
            if stage == .running { stage = .idle }
            return
        }
        plan = active.plan
        start = active.start
        now = .now
        if now >= end {
            // Finished while the app was away. The walk ended when it was
            // planned to, not now.
            Task { await finish(at: end) }
            return
        }
        if stage != .running {
            stage = .running
            startCounting()
            startTicking()
            reattachActivity()
        }
        Task {
            await refreshTotals()
            await refreshPermissions()
        }
    }

    /// Re-reads both permissions, which can change in Settings mid-walk.
    func refreshPermissions() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: cuesAllowed = true
        case .denied: cuesAllowed = false
        default: break
        }
        #if canImport(ActivityKit)
        liveActivitiesAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
        #endif
    }

    // MARK: - End

    /// Ends the walk now, before its planned end.
    func endEarly() {
        guard stage == .running else { return }
        Task { await finish(at: min(.now, end)) }
    }

    /// Back to the start card, after the summary.
    func dismissSummary() {
        stage = .idle
    }

    private func finish(at endDate: Date) async {
        guard !isFinishing, WalkLog.active != nil || stage == .running else { return }
        isFinishing = true
        defer { isFinishing = false }
        ticker?.cancel()
        ticker = nil
        pedometer.stopUpdates()
        WalkLog.active = nil
        cancelCues()

        // A walk ended within its first minute was a mis-tap. Keep nothing,
        // and go straight back to the start card.
        if endDate.timeIntervalSince(start) < Self.shortestKept {
            endActivity(steps: steps, immediately: true)
            stage = .idle
            return
        }

        let totals = await Self.query(pedometer, from: start, to: endDate)
        let perMinute = await stepsPerMinute(to: endDate)
        let summary = plan.summarize(stepsPerMinute: perMinute)

        let record = WalkRecord(plan: plan,
                                start: start,
                                end: endDate,
                                steps: totals?.steps ?? steps,
                                distance: totals?.distance ?? distance,
                                minutesAtCadence: summary.minutesAtCadence,
                                briskCadence: summary.briskCadence)
        WalkLog.append(record)
        lastWalk = record
        now = endDate
        steps = record.steps
        stage = .finished(record)
        endActivity(steps: record.steps)

        if record.completed, ReviewPacing.walkCompleted() {
            ReviewPacing.markAsked()
            reviewRequests += 1
        }
    }

    // MARK: - Counting

    private func startCounting() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.startUpdates(from: start) { [weak self] data, _ in
            guard let data else { return }
            let steps = data.numberOfSteps.intValue
            let distance = data.distance?.doubleValue
            // `currentCadence` is steps per *second*.
            let cadence = data.currentCadence.map { Int(($0.doubleValue * 60).rounded()) }
            DispatchQueue.main.async {
                guard let self, self.stage == .running else { return }
                self.steps = steps
                self.distance = distance
                if let cadence {
                    self.cadence = cadence
                    self.lastCadenceUpdate = .now
                }
                self.pushActivityIfDue()
            }
        }
    }

    /// The pedometer's record since the start, which covers any stretch the
    /// app spent suspended.
    private func refreshTotals() async {
        guard let totals = await Self.query(pedometer, from: start, to: .now),
              stage == .running else { return }
        steps = max(steps, totals.steps)
        if let distance = totals.distance { self.distance = distance }
        pushActivityIfDue(force: true)
    }

    private func startTicking() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func tick() {
        guard stage == .running else { return }
        now = .now
        if now >= end {
            Task { await finish(at: end) }
            return
        }

        // The pedometer stops reporting cadence when walking stops, so an old
        // reading is a standstill, not a pace.
        if let last = lastCadenceUpdate, now.timeIntervalSince(last) > 6 {
            cadence = 0
        }

        // The nudge: once per brisk phase, after a sustained stretch of
        // walking under the line. Standing still at a crossing is not walking
        // slowly, so a zero never starts the clock.
        guard let index = phaseIndex, phase?.pace == .brisk,
              cadence > 0, cadence < WalkPlan.briskCadence else {
            underLineSince = nil
            return
        }
        let since = underLineSince ?? now
        underLineSince = since
        if now.timeIntervalSince(since) >= WalkPlan.nudgeAfter, nudgedPhase != index {
            nudgedPhase = index
            nudges += 1
        }
    }

    private func stepsPerMinute(to endDate: Date) async -> [Int] {
        let minutes = Int(endDate.timeIntervalSince(start) / 60)
        guard minutes > 0, CMPedometer.isStepCountingAvailable() else { return [] }
        var result: [Int] = []
        for minute in 0..<minutes {
            let from = start.addingTimeInterval(TimeInterval(minute) * 60)
            let steps = await Self.query(pedometer, from: from, to: from.addingTimeInterval(60))?.steps ?? 0
            result.append(steps)
        }
        return result
    }

    private nonisolated static func query(_ pedometer: CMPedometer, from: Date, to: Date) async
        -> (steps: Int, distance: Double?)? {
        guard CMPedometer.isStepCountingAvailable(), to > from else { return nil }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: from, to: to) { data, _ in
                continuation.resume(returning: data.map { ($0.numberOfSteps.intValue, $0.distance?.doubleValue) })
            }
        }
    }

    // MARK: - Cues

    /// Every pace change, and the end, as a notification scheduled now.
    ///
    /// Permission is asked here, at the first Start, where the reason is
    /// obvious. Refused, the walk still works; it just cannot tap you on the
    /// shoulder while the app is in your pocket.
    @discardableResult
    private func scheduleCues(for plan: WalkPlan, from start: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        cancelCues()

        for (offset, phase) in plan.phases.enumerated().dropFirst() {
            let content = UNMutableNotificationContent()
            content.title = phase.pace == .brisk ? "Brisk for 3 minutes" : "Easy for 3 minutes"
            content.body = phase.pace == .brisk
                ? "Round \(phase.round) of \(plan.rounds). Aim for \(WalkPlan.briskCadence)+ steps a minute."
                : "Round \(phase.round) of \(plan.rounds). Walk at an easy pace."
            content.sound = .default
            content.interruptionLevel = .active
            schedule(content, id: "\(NotificationRelay.walkPrefix)\(offset)",
                     at: start.addingTimeInterval(phase.start))
        }

        let done = UNMutableNotificationContent()
        done.title = "Walk done"
        done.body = "Open Gait to see your minutes."
        done.sound = .default
        schedule(done, id: "\(NotificationRelay.walkPrefix)end", at: start.addingTimeInterval(plan.duration))
        return true
    }

    private func schedule(_ content: UNNotificationContent, id: String, at date: Date) {
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private func cancelCues() {
        let center = UNUserNotificationCenter.current()
        let ids = (0...WalkPlan.intervalRounds.max()! * 2).map { "\(NotificationRelay.walkPrefix)\($0)" }
            + ["\(NotificationRelay.walkPrefix)end"]
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    // MARK: - Live Activity

    private func startActivity() {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        endStrayActivities()
        let attributes = WalkActivityAttributes(plan: plan, start: start)
        let content = ActivityContent(state: WalkActivityAttributes.ContentState(steps: steps),
                                      staleDate: end.addingTimeInterval(60))
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        #endif
    }

    private func reattachActivity() {
        #if canImport(ActivityKit)
        if currentActivity == nil { startActivity() }
        #endif
    }

    private func pushActivityIfDue(force: Bool = false) {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        // ActivityKit budgets updates; a step count needs no more than one
        // every few seconds.
        guard force || (steps != lastActivitySteps && Date.now.timeIntervalSince(lastActivityPush) >= 5) else { return }
        lastActivitySteps = steps
        lastActivityPush = .now
        let content = ActivityContent(state: WalkActivityAttributes.ContentState(steps: steps),
                                      staleDate: end.addingTimeInterval(60))
        Task { await activity.update(content) }
        #endif
    }

    private func endActivity(steps: Int, immediately: Bool = false) {
        #if canImport(ActivityKit)
        let content = ActivityContent(state: WalkActivityAttributes.ContentState(steps: steps, ended: true),
                                      staleDate: nil)
        let policy: ActivityUIDismissalPolicy = immediately ? .immediate : .after(.now.addingTimeInterval(15 * 60))
        for activity in Activity<WalkActivityAttributes>.activities {
            Task { await activity.end(content, dismissalPolicy: policy) }
        }
        #endif
    }

    #if canImport(ActivityKit)
    private var currentActivity: Activity<WalkActivityAttributes>? {
        Activity<WalkActivityAttributes>.activities.first { $0.attributes.start == start }
    }

    /// An activity from an earlier walk that never got its end (the app was
    /// killed), which would otherwise sit on the Lock Screen beside this one.
    private func endStrayActivities() {
        for activity in Activity<WalkActivityAttributes>.activities where activity.attributes.start != start {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
    #endif

    // MARK: - Screenshots

    private var previewStaged = false

    /// `-GaitUIScene walk` is round two of five, brisk, on pace;
    /// `walkdone` is that walk's summary. Any other scene shows a last walk on
    /// the start card. The simulator has no pedometer, so all of it is fixtures.
    private func stagePreview() {
        guard !previewStaged else { return }
        previewStaged = true
        cuesAllowed = true
        let plan = WalkPlan.standard
        let yesterday = Date.now.addingTimeInterval(-26 * 3600)
        lastWalk = WalkRecord(plan: plan, start: yesterday, end: yesterday.addingTimeInterval(plan.duration),
                              steps: 3_284, distance: 2_610, minutesAtCadence: 17, briskCadence: 113)

        switch PreviewData.scene {
        case "walk":
            self.plan = plan
            start = .now.addingTimeInterval(-(7 * 60 + 25))
            now = .now
            steps = 812
            distance = 640
            cadence = 114
            lastCadenceUpdate = .distantFuture
            stage = .running
            startTicking()
            startActivity()
        case "walkdone":
            let start = Date.now.addingTimeInterval(-plan.duration)
            let record = WalkRecord(plan: plan, start: start, end: .now,
                                    steps: 3_412, distance: 2_720, minutesAtCadence: 18, briskCadence: 114)
            self.plan = plan
            self.start = start
            now = .now
            steps = record.steps
            lastWalk = record
            stage = .finished(record)
        default:
            break
        }
    }
}
