import Foundation
import UserNotifications

/// The Friday evening review reminder, with its own tone ("plan-" identifiers).
/// The daily focus line now rides on the 6:10 morning reminder (DayReminders).
enum GoalReminders {
    static let prefix = "plan-"
    /// Old daily ids are still removed so nothing from 3.x keeps firing.
    static var allIDs: [String] { (0..<7).map { "\(prefix)\($0)" } + ["\(prefix)review"] }

    @MainActor
    static func sync(_ life: LifeStore) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: allIDs)
        let p = life.data.planner
        guard !ReminderGate.alarmActive, p.reviewReminder else { return }

        let review = UNMutableNotificationContent()
        review.title = "يوم المراجعة 📋"
        review.body = "خمس دقايق بـ«يومي ← الأسبوع»: شو أنجزت، شو ما خلص، وشو بتحسّن الأسبوع الجاي."
        // Its own tone, so the review is recognisable without looking at the phone.
        review.sound = UNNotificationSound(named: UNNotificationSoundName("review_tone.wav"))
        review.interruptionLevel = .timeSensitive
        var at = DateComponents()
        at.weekday = 6                      // Friday
        at.hour = p.reviewMinute / 60
        at.minute = p.reviewMinute % 60
        center.add(UNNotificationRequest(
            identifier: "\(prefix)review", content: review,
            trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: true)))
    }
}
