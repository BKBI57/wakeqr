import Foundation
import UserNotifications

/// iOS keeps only the 64 soonest pending notifications per app, and the alarm's safety net
/// needs 61 of them. While the alarm is armed, ringing or waiting on its follow-up check,
/// every other reminder (routine, Ahd, goals) is cleared so it can never push the alarm out;
/// they are rebuilt as soon as the alarm is done.
@MainActor
enum ReminderGate {
    static var alarmActive = false

    static let otherPrefixes = ["routine-", AhdNotifier.prefix, GoalReminders.prefix, DayReminders.prefix]

    static func clearOthers() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: AhdNotifier.allIDs + GoalReminders.allIDs)
        let prefixes = otherPrefixes
        center.getPendingNotificationRequests { pending in
            let ids = pending.map(\.identifier).filter { id in prefixes.contains { id.hasPrefix($0) } }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
