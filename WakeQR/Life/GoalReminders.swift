import Foundation
import UserNotifications

/// The daily focus reminder and the Saturday review reminder ("plan-" identifiers).
/// The next seven mornings are scheduled one by one, each with a different line and a
/// different goal, so the reminder never turns into background noise. Rebuilt on every launch
/// and every goals change, so it keeps rolling forward.
enum GoalReminders {
    static let prefix = "plan-"
    static let days = 7
    static var allIDs: [String] { (0..<days).map { "\(prefix)\($0)" } + ["\(prefix)review"] }

    @MainActor
    static func sync(_ life: LifeStore) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: allIDs)
        guard !ReminderGate.alarmActive, life.data.goals.reminderOn else { return }

        let cal = Calendar.current
        let minute = life.data.goals.reminderMinute
        let now = Date()
        var slot = 0
        for offset in 0...days where slot < days {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)),
                  let fire = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day),
                  fire > now else { continue }
            let content = UNMutableNotificationContent()
            content.title = FocusQuotes.line(for: day)
            var body = life.focusLine(for: day) ?? "اكتب أهدافك بـ«يومي ← السنة/الربع» عشان أذكّرك فيها كل يوم."
            let top = life.top3(on: day).filter { !$0.isEmpty }
            if let first = top.first { body += "\nأولوية اليوم: \(first)" }
            content.body = body
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            center.add(UNNotificationRequest(
                identifier: "\(prefix)\(slot)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            slot += 1
        }

        // Saturday evening: the weekly review.
        let review = UNMutableNotificationContent()
        review.title = "يوم المراجعة 📋"
        review.body = "خمس دقايق بتبويب الصحة ← التقدّم: شو أنجزت، شو فاتك وليش، وشو بتغيّر."
        // Its own tone, so the review is recognisable without looking at the phone.
        review.sound = UNNotificationSound(named: UNNotificationSoundName("review_tone.wav"))
        review.interruptionLevel = .timeSensitive
        var at = DateComponents()
        at.weekday = 7
        at.hour = 20
        at.minute = 30
        center.add(UNNotificationRequest(
            identifier: "\(prefix)review", content: review,
            trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: true)))
    }
}
