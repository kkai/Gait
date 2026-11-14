import AppIntents
import Foundation

/// Hands a walk request from an App Intent to the app.
///
/// `StartWalkIntent` opens the app (`openAppWhenRun`), but its `perform()` may
/// run before, after or without the app's own launch path, and from Control
/// Center it can run in the widget extension's process. So the intent never
/// touches `WalkSession`; it leaves the plan in the App Group and the app
/// collects it.
///
/// **How the app consumes it.** Call `WalkIntentBridge.takePending()` from
/// `WalkSession.restore()` (every launch and every return to the foreground).
/// A non-nil plan means "start this walk now", unless a walk is already under
/// way, in which case the request is simply dropped. `takePending()` clears the
/// request, so a plan is started at most once. While the app is already
/// running, `request(_:)` also posts `WalkIntentBridge.didRequest` on the main
/// queue's `NotificationCenter.default`; observe it to call `takePending()`
/// again without waiting for a scene phase change.
///
/// A request older than `maxAge` is ignored: a walk asked for minutes ago and
/// never collected (the app was killed, the launch failed) must not start by
/// surprise on some later launch.
nonisolated enum WalkIntentBridge {

    private static let planKey = "pendingWalkPlan"
    private static let dateKey = "pendingWalkDate"

    /// How long a request stays good.
    static let maxAge: TimeInterval = 120

    /// Posted (in-process, main queue) after `request(_:)` stores a plan.
    static let didRequest = Notification.Name("de.kaikunze.Gait.walkIntentDidRequest")

    /// Stores `plan` as the walk to start, replacing any earlier request.
    static func request(_ plan: WalkPlan, at date: Date = .now) {
        guard let data = try? JSONEncoder().encode(plan) else { return }
        SharedStore.defaults.set(data, forKey: planKey)
        SharedStore.defaults.set(date, forKey: dateKey)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: didRequest, object: nil)
        }
    }

    /// The requested plan, if one is waiting and is younger than `maxAge`.
    /// Always clears the stored request, fresh or stale.
    static func takePending(now: Date = .now) -> WalkPlan? {
        let defaults = SharedStore.defaults
        let data = defaults.data(forKey: planKey)
        let date = defaults.object(forKey: dateKey) as? Date
        defaults.removeObject(forKey: planKey)
        defaults.removeObject(forKey: dateKey)

        guard let data, let date else { return nil }
        let age = now.timeIntervalSince(date)
        // A small negative age tolerates clock skew between processes; a date
        // far in the future is a changed clock and is not trusted.
        guard age >= -5, age <= maxAge else { return nil }
        return try? JSONDecoder().decode(WalkPlan.self, from: data)
    }
}

/// The walks an intent can start: the same choices the start card offers.
nonisolated enum WalkChoice: String, AppEnum {
    case intervals5
    case intervals4
    case intervals3
    case brisk10
    case brisk20
    case brisk30

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Walk")

    static let caseDisplayRepresentations: [WalkChoice: DisplayRepresentation] = [
        .intervals5: DisplayRepresentation(title: "Interval walk, 30 min", subtitle: "5 rounds"),
        .intervals4: DisplayRepresentation(title: "Interval walk, 24 min", subtitle: "4 rounds"),
        .intervals3: DisplayRepresentation(title: "Interval walk, 18 min", subtitle: "3 rounds"),
        .brisk10: DisplayRepresentation(title: "Brisk walk, 10 min"),
        .brisk20: DisplayRepresentation(title: "Brisk walk, 20 min"),
        .brisk30: DisplayRepresentation(title: "Brisk walk, 30 min"),
    ]

    var plan: WalkPlan {
        switch self {
        case .intervals5: .intervals(rounds: 5)
        case .intervals4: .intervals(rounds: 4)
        case .intervals3: .intervals(rounds: 3)
        case .brisk10: .brisk(minutes: 10)
        case .brisk20: .brisk(minutes: 20)
        case .brisk30: .brisk(minutes: 30)
        }
    }
}

/// Opens the app and starts a guided walk. Siri, Shortcuts, Spotlight, the
/// Action button and the Control Center control (`StartWalkControl`) all run
/// this one intent. It lives in Common so the widget extension has it too,
/// which a control needs. The phrases are in the apps' `WalkShortcuts`, since
/// an `AppShortcutsProvider` may only exist in the app.
struct StartWalkIntent: AppIntent {

    static let title: LocalizedStringResource = "Start a Guided Walk"
    static let description = IntentDescription("Opens the app and starts a guided walk.")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Walk", default: .intervals5)
    var walk: WalkChoice

    init() {}

    init(walk: WalkChoice) {
        self.walk = walk
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Start \(\.$walk)")
    }

    func perform() async throws -> some IntentResult {
        WalkIntentBridge.request(walk.plan)
        return .result()
    }
}
