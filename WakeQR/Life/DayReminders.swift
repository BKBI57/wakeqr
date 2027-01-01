import Foundation
import UserNotifications

/// Short reminders through the day ("day-" identifiers), for today and tomorrow:
/// 6:10 write the 3 priorities and the rough plan · the start of each period with what's planned
/// in it · 21:30 tick what got done and move the rest to tomorrow.
/// Rebuilt whenever the plan changes and every time the app opens, so it keeps rolling forward.
enum DayReminders {
    static let prefix = "day-"

    @MainActor
    static func sync(_ life: LifeStore) {
        let center = UNUserNotificationCenter.current()
        let p = life.data.planner
        let paused = ReminderGate.alarmActive

        let cal = Calendar.current
        let now = Date()
        var requests: [UNNotificationRequest] = []
        func add(_ id: String, _ day: Date, _ minute: Int, _ title: String, _ body: String) {
            guard let fire = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), fire > now else { return }
            let c = UNMutableNotificationContent()
            c.title = title
            c.body = body
            c.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            requests.append(UNNotificationRequest(identifier: "\(prefix)\(LifeStore.key(day))-\(id)", content: c,
                                                  trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }

        for offset in 0...1 {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)) else { continue }
            if p.morningReminder {
                var body = "اكتب أهم ٣ لليوم وخطتك التقريبية."
                if let line = life.focusLine(for: day) { body += "\n\(line)" }
                add("morning", day, p.morningReminderMinute, "صباح الخير ☀️", body)
            }
            if p.periodReminders {
                for period in life.periods(on: day) {
                    let plan = life.periodPlan(period, on: day)
                    add(period.id.uuidString, day, period.start, "⏰ \(period.title) · \(period.timeText)",
                        plan.isEmpty ? "شو بدك تعمل بهالفترة؟" : plan)
                }
            }
            if p.nightReminder {
                add("night", day, p.nightMinute, "شو خلص اليوم؟ 🌙",
                    "علّم على اللي خلص، والباقي أجّله لبكرا بكبسة وحدة.")
            }
        }
        // Old ones are removed first, then the new set is added, in one go.
        let fresh = paused ? [] : Array(requests.prefix(20))
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for r in fresh { center.add(r) }
        }
    }
}
