import Foundation
import UserNotifications

/// Safety net for Plan B: if the app gets killed before the alarm, ~60 stacked local
/// notifications (the iOS pending limit is 64) still fire with sound.
/// Escalating schedule: a rapid burst first (every 2s), then sustained fire every 45s,
/// covering about 32 minutes — dismissing one notification never stops the next.
enum NotificationScheduler {

    static let burstCount = 20
    static let burstSpacing: TimeInterval = 2
    static let sustainCount = 40
    static let sustainSpacing: TimeInterval = 45

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func scheduleSafetyNet(at fireDate: Date, sound: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: alarmIDs)

        let content = UNMutableNotificationContent()
        content.title = "استيقظ! ⏰"
        content.body = "افتح WakeQR وامسح رمز QR لإيقاف المنبه"
        content.sound = UNNotificationSound(named: UNNotificationSoundName("\(sound).wav"))
        content.interruptionLevel = .timeSensitive

        var offsets: [TimeInterval] = []
        for i in 0..<burstCount { offsets.append(Double(i) * burstSpacing) }
        let burstEnd = Double(burstCount) * burstSpacing
        for i in 0..<sustainCount { offsets.append(burstEnd + Double(i + 1) * sustainSpacing) }

        let cal = Calendar.current
        for (i, offset) in offsets.enumerated() {
            let date = fireDate.addingTimeInterval(offset)
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: "wakeqr-net-\(i)", content: content, trigger: trigger)
            center.add(request)
        }
    }

    /// One reminder that the follow-up cancel window has opened. Added on top of an already
    /// scheduled safety net, so it must not clear pending requests.
    static func scheduleFollowUpReminder(at date: Date, minutesLeft: Int, late: Bool = false) {
        let content = UNMutableNotificationContent()
        content.title = late ? "فحص الاستيقاظ بعد \(minutesLeft) دقايق ⏰" : "ما زلت صاحيًا؟"
        content.body = late
            ? "رح يرن عشان تتأكد إنك ما رجعت نمت. بتطفيه بزر عادي، بدون QR. إذا إنت صاحي أو طالع، افتح WakeQR وألغيه."
            : "باقي \(minutesLeft) دقائق قبل أن يرن المنبّه مجددًا. افتح WakeQR لتأكيد أنك صاحٍ."
        content.sound = .default
        content.interruptionLevel = .timeSensitive

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "wakeqr-followup-unlock", content: content, trigger: trigger))
    }

    /// Every identifier the alarm uses. Only these are cleared, so the dashboard's routine
    /// reminders (prefix "routine-") survive the alarm being set or stopped.
    static var alarmIDs: [String] {
        (0..<(burstCount + sustainCount)).map { "wakeqr-net-\($0)" } + ["wakeqr-followup-unlock"]
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: alarmIDs)
        center.removeDeliveredNotifications(withIdentifiers: alarmIDs)
    }
}
