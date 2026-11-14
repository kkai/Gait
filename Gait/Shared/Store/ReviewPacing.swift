import Foundation

/// When the app may ask for a rating. One policy, two moments.
///
/// The goal-reached moment asks on the third day a goal is reached (see
/// `TrailHeroView`); a finished guided walk asks on the second walk completed
/// in full. Whichever comes first asks, and nothing asks twice. StoreKit caps
/// prompts anyway, but a second request a week after the first spends the
/// cap on a moment nobody chose.
enum ReviewPacing {

    private static let askedKey = "reviewRequested"
    private static let walksKey = "completedWalkCount"

    /// The completed walk on which to ask.
    static let askOnWalk = 2

    static var hasAsked: Bool { UserDefaults.standard.bool(forKey: askedKey) }

    static func markAsked() { UserDefaults.standard.set(true, forKey: askedKey) }

    /// Counts a walk finished in full and says whether this is the one to ask on.
    static func walkCompleted() -> Bool {
        let count = UserDefaults.standard.integer(forKey: walksKey) + 1
        UserDefaults.standard.set(count, forKey: walksKey)
        return count == askOnWalk && !hasAsked
    }
}
