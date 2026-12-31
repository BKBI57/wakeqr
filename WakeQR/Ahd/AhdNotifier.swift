import Foundation
import UserNotifications

/// Ahd's local reminders. Only identifiers starting with "ahd-" are touched, so the wake-up
/// alarm ("wakeqr-"), routine ("routine-") and goal ("plan-") reminders are left alone.
/// iOS keeps at most 64 pending notifications per app and the alarm needs 61 of them on the
/// night it is armed, so Ahd keeps its share small and steps aside while the alarm is active.
enum AhdNotifier {

    static let prefix = "ahd-"
    static let nagSpacing: TimeInterval = 15 * 60
    static let maxPending = 16

    static var allIDs: [String] { (0..<maxPending).map { "\(prefix)\($0)" } + ["\(prefix)daily"] }

    @MainActor
    static func reschedule(_ store: AhdStore) {
        let center = UNUserNotificationCenter.current()
        let alarmActive = ReminderGate.alarmActive
        let setUp = store.isSetUp
        let owed = store.totalOwed
        let partner = store.partnerName
        let pending = store.pendingDay != nil
        let next = store.nextCheckDate
        let hour = store.checkHour

        // Fixed identifiers, so clearing is synchronous and two quick reschedules can't interleave.
        center.removePendingNotificationRequests(withIdentifiers: allIDs)
        do {
            guard setUp, !alarmActive else { return }

            var items: [(date: Date, title: String, body: String)] = []
            let now = Date()
            if owed > 0 {
                for k in 0..<8 {
                    items.append((now.addingTimeInterval(60 + Double(k) * nagSpacing),
                                  "عليك \(owed) دينار لـ\(partner) 💸",
                                  "ادفعها، وبعدين افتح عهد واكتب إنك دفعت."))
                }
            }
            if pending {
                for k in 0..<8 {
                    items.append((now.addingTimeInterval(90 + Double(k) * nagSpacing),
                                  "لسا ما جاوبت 🤝", "افتح تبويب عهد وجاوب على أسئلة اليوم."))
                }
            } else if let next {
                // The daily repeating reminder below covers the exact time; these follow it up.
                for k in 1...6 {
                    items.append((next.addingTimeInterval(Double(k) * nagSpacing),
                                  "لسا ما جاوبت 🤝", "افتح تبويب عهد وجاوب على أسئلة اليوم."))
                }
            }

            let cal = Calendar.current
            for (i, item) in items.prefix(maxPending).enumerated() {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default
                content.interruptionLevel = .timeSensitive
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.date)
                center.add(UNNotificationRequest(
                    identifier: "\(prefix)\(i)", content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }

            // Every day at the check time, even if the app isn't opened for a while.
            let daily = UNMutableNotificationContent()
            daily.title = "وقت العهد 🤝"
            daily.body = "جاوب على أسئلة اليوم بتبويب عهد."
            daily.sound = .default
            daily.interruptionLevel = .timeSensitive
            var at = DateComponents()
            at.hour = hour
            at.minute = 0
            center.add(UNNotificationRequest(
                identifier: "\(prefix)daily", content: daily,
                trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: true)))
        }
    }
}
