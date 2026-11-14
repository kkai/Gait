import Foundation
import Observation
import UserNotifications

/// The app's one notification delegate.
///
/// Walk cues are for a phone in a pocket. With the app open the walk screen
/// already gives the same cue as a haptic, so a banner on top would say it
/// twice; those are swallowed in the foreground. Everything else shows.
///
/// A tapped notification leaves its identifier in `route`, for whichever
/// screen knows what it means (Gait Pro's weekly note opens Mobility).
@Observable
final class NotificationRelay: NSObject, UNUserNotificationCenterDelegate {

    static let shared = NotificationRelay()

    nonisolated static let walkPrefix = "walk-"
    nonisolated static let weeklyNote = "weekly-note"

    /// The identifier of the last notification tapped, until a screen takes it.
    var route: String?

    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        notification.request.identifier.hasPrefix(Self.walkPrefix) ? [] : [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let identifier = response.notification.request.identifier
        await MainActor.run { self.route = identifier }
    }
}
