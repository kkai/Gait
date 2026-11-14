// Pro-only. Compiled out of the free app entirely; see `MobilityStore`.
#if GAITPRO
import Foundation
import UserNotifications

/// The opt-in Sunday note that the week's comparison is ready.
///
/// Its text is the same every week and carries **no measurement**: a
/// notification shows on the Lock Screen to whoever picks the phone up, and a
/// walking-speed figure there would be health data on display. The numbers
/// are one tap away, on the Mobility tab.
enum WeeklyNote {

    static let enabledKey = "weeklyNoteEnabled"

    /// Sunday, six in the evening, local time.
    static let schedule = DateComponents(hour: 18, weekday: 1)

    /// Whether notifications are still allowed. Turned off in Settings, the
    /// switch would otherwise stay on for a note that can never arrive.
    static func isDeliverable() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Brings the pending notification in line with the setting. Turning it on
    /// asks for permission, at the moment the reason is obvious.
    @discardableResult
    static func apply(enabled: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [NotificationRelay.weeklyNote])
        guard enabled else { return false }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Your week of walking"
        content.body = "See how your walking compares with your usual."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: schedule, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: NotificationRelay.weeklyNote,
                                                    content: content, trigger: trigger))
        return true
    }
}
#endif
