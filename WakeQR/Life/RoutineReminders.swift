import Foundation
import UserNotifications

/// Local reminders for routine blocks that have "reminder" switched on.
/// Kept apart from the alarm: it only touches identifiers that start with "routine-",
/// and the alarm only touches its own "wakeqr-" identifiers.
enum RoutineReminders {
    static let prefix = "routine-"
    /// iOS keeps at most 64 pending notifications and the alarm safety net needs 61 of them
    /// on the night it is armed, so routine reminders are capped.
    static let maxReminders = 20

    /// `paused` is true while the alarm is active (see ReminderGate): old ones are cleared, none added.
    static func sync(_ routine: [Activity], paused: Bool = false) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            if paused { return }

            var count = 0
            for a in routine where a.reminder && a.kind != .wake {
                let days = a.weekdays.isEmpty ? Array(1...7) : a.weekdays
                for wd in days {
                    guard count < maxReminders else { return }
                    var c = DateComponents()
                    c.weekday = wd
                    c.hour = a.minute / 60
                    c.minute = a.minute % 60
                    let content = UNMutableNotificationContent()
                    content.title = a.title
                    content.body = a.details.isEmpty ? "حان وقتها حسب روتينك" : a.details
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: true)
                    center.add(UNNotificationRequest(identifier: "\(prefix)\(a.id.uuidString)-\(wd)", content: content, trigger: trigger))
                    count += 1
                }
            }
        }
    }
}
