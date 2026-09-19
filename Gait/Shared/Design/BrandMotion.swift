import SwiftUI

/// Named animations. Views do not write animation values inline.
///
/// This exists partly to stop a specific bug recurring: the two progress rings
/// this design replaces both carried `.animation(.easeOut(duration: 10), ...)`,
/// copy-pasted between them, which made the ring crawl for ten seconds.
enum BrandMotion {

    /// The trail filling in as steps arrive.
    ///
    /// Returns `nil` under Reduce Motion, which snaps the trail to its final
    /// state rather than travelling to it. Callers pass
    /// `@Environment(\.accessibilityReduceMotion)`.
    static func trailFill(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .smooth(duration: 0.55)
    }

    /// The trail walking in from empty when the app is opened.
    ///
    /// Longer than `trailFill` on purpose, since the point is to watch the day
    /// being retraced, and scaled by how far there is to go so a near-empty
    /// day does not dawdle. Capped at 1.6 seconds: see the note above about the
    /// ten-second ring before raising it.
    static func walkIn(progress: Double, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.6 + 1.0 * min(max(progress, 0), 1))
    }

    /// A metric value changing.
    static func valueChange(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.3)
    }

    /// Reaching the day's goal. The one moment in the app that earns a bounce.
    static func celebrate(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .bouncy(duration: 1.0)
    }
}
