import Foundation

/// Goals planner actions on the same saved file as the rest of the dashboard.
extension LifeStore {

    // MARK: Goals

    func goals(in period: String) -> [Goal] {
        data.goals.goals.filter { $0.period == period }
    }

    /// Year goals, one row per life area in the fixed order.
    func yearGoals(_ year: String) -> [Goal] {
        goals(in: year).sorted {
            (LifeArea.allCases.firstIndex(of: $0.area) ?? 0) < (LifeArea.allCases.firstIndex(of: $1.area) ?? 0)
        }
    }

    func saveGoal(_ goal: Goal) {
        var g = goal
        g.steps.removeAll { $0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        if let i = data.goals.goals.firstIndex(where: { $0.id == g.id }) {
            data.goals.goals[i] = g
        } else {
            data.goals.goals.append(g)
        }
    }

    func deleteGoal(_ id: UUID) {
        data.goals.goals.removeAll { $0.id == id }
    }

    func toggleStep(goal: UUID, step: UUID) {
        guard let gi = data.goals.goals.firstIndex(where: { $0.id == goal }),
              let si = data.goals.goals[gi].steps.firstIndex(where: { $0.id == step }) else { return }
        data.goals.goals[gi].steps[si].done.toggle()
    }

    // MARK: Month

    func month(_ key: String) -> MonthPlan { data.goals.months[key] ?? MonthPlan() }

    func updateMonth(_ key: String, _ change: (inout MonthPlan) -> Void) {
        var m = month(key)
        change(&m)
        data.goals.months[key] = m
    }

    func habitDone(_ index: Int, on date: Date) -> Bool {
        month(Period.month(date)).ticks[LifeStore.key(date)]?.contains(index) ?? false
    }

    func toggleHabit(_ index: Int, on date: Date) {
        let day = LifeStore.key(date)
        updateMonth(Period.month(date)) { m in
            var t = m.ticks[day] ?? []
            if let i = t.firstIndex(of: index) { t.remove(at: i) } else { t.append(index) }
            m.ticks[day] = t
        }
    }

    /// How many days of `month` habit `index` was ticked.
    func habitCount(_ index: Int, month key: String) -> Int {
        month(key).ticks.values.filter { $0.contains(index) }.count
    }

    /// Removing a habit shifts the ticks of the ones after it so they stay attached to the right habit.
    func removeHabit(_ index: Int, month key: String) {
        updateMonth(key) { m in
            guard m.habits.indices.contains(index) else { return }
            m.habits.remove(at: index)
            for (day, list) in m.ticks {
                m.ticks[day] = list.compactMap { $0 == index ? nil : ($0 > index ? $0 - 1 : $0) }
            }
        }
    }

    func setPages(_ pages: Int, on date: Date) {
        updateMonth(Period.month(date)) { $0.book.pages[LifeStore.key(date)] = max(0, pages) }
    }

    // MARK: Day: three priorities

    func top3(on date: Date) -> [String] { day(date).top3 }

    func setTop3(_ index: Int, _ text: String, on date: Date) {
        guard (0..<3).contains(index) else { return }
        updateDay(date) { $0.top3[index] = text }
    }

    func toggleTop3(_ index: Int, on date: Date) {
        guard (0..<3).contains(index) else { return }
        updateDay(date) { $0.top3Done[index].toggle() }
    }

    // MARK: Week review (Sunday → Saturday)

    /// The Saturday that ends the week containing `date`.
    static func saturday(endingWeekOf date: Date) -> Date {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        let wd = cal.component(.weekday, from: start)          // 1 = Sunday … 7 = Saturday
        return cal.date(byAdding: .day, value: 7 - wd, to: start) ?? start
    }

    func review(for saturday: Date) -> WeeklyReview {
        data.goals.reviews[LifeStore.key(saturday)] ?? WeeklyReview()
    }

    func setReview(_ r: WeeklyReview, for saturday: Date) {
        data.goals.reviews[LifeStore.key(saturday)] = r
    }

    struct WeekStats: Equatable {
        var habitTicks = 0, habitSlots = 0
        var top3Done = 0, top3Set = 0
        var tasksDone = 0
        var missedTasks: [String] = []
    }

    /// Numbers for the review form: routine, priorities and tasks of the week ending on `saturday`.
    func weekStats(endingOn saturday: Date) -> WeekStats {
        var s = WeekStats()
        let cal = Calendar.current
        for back in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: -back, to: saturday) else { continue }
            let habits = month(Period.month(d)).habits.count
            s.habitSlots += habits
            s.habitTicks += (month(Period.month(d)).ticks[LifeStore.key(d)] ?? []).filter { $0 < habits }.count
            let rec = day(d)
            for i in 0..<3 where !rec.top3[i].trimmingCharacters(in: .whitespaces).isEmpty {
                s.top3Set += 1
                if rec.top3Done[i] { s.top3Done += 1 }
            }
            for t in tasks(on: d) {
                if t.done { s.tasksDone += 1 } else { s.missedTasks.append(t.title) }
            }
        }
        return s
    }

    /// The week as plain text, to share (WhatsApp, Notes, or paste it to Claude to review together).
    func weekSummaryText(endingOn saturday: Date) -> String {
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -6, to: saturday) ?? saturday
        let st = weekStats(endingOn: saturday)
        let r = review(for: saturday)
        func d(_ x: Date) -> String { x.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "ar"))) }
        var lines = ["📋 مراجعة الأسبوع: \(d(start)) – \(d(saturday))",
                     "الأولويات: \(st.top3Done) من \(st.top3Set) · المهام المنجزة: \(st.tasksDone) · العادات: \(st.habitTicks) من \(st.habitSlots)",
                     ""]
        lines.append("أولويات الأيام:")
        for back in (0..<7).reversed() {
            guard let x = cal.date(byAdding: .day, value: -back, to: saturday) else { continue }
            let rec = day(x)
            let items = (0..<3).compactMap { i -> String? in
                let t = rec.top3[i].trimmingCharacters(in: .whitespaces)
                return t.isEmpty ? nil : (rec.top3Done[i] ? "✓ " : "✗ ") + t
            }
            if !items.isEmpty { lines.append("• \(LifeStore.weekdayName(LifeStore.weekday(x))): " + items.joined(separator: "، ")) }
        }
        if !st.missedTasks.isEmpty {
            lines.append("")
            lines.append("مهام فاتتني: " + st.missedTasks.joined(separator: "، "))
        }
        let q = goals(in: Period.quarter(saturday))
        if !q.isEmpty {
            lines.append("")
            lines.append("أهداف الربع:")
            for (i, g) in q.enumerated() {
                lines.append("\(i + 1). \(g.title) (\(g.steps.filter(\.done).count)/\(g.steps.count) خطوات)")
            }
        }
        let m = goals(in: Period.month(saturday))
        if !m.isEmpty {
            lines.append("أهداف الشهر: " + m.map(\.title).joined(separator: "، "))
        }
        if !r.isEmpty {
            lines.append("")
            if r.score > 0 { lines.append("تقييمي: \(r.score)/10") }
            if !r.wins.isEmpty { lines.append("أنجزت: \(r.wins)") }
            if !r.missed.isEmpty { lines.append("فاتني: \(r.missed)" + (r.why.isEmpty ? "" : " — السبب: \(r.why)")) }
            if !r.change.isEmpty { lines.append("بغيّر: \(r.change)") }
            if !r.nextFocus.isEmpty { lines.append("أولويتي للأسبوع الجاي: \(r.nextFocus)") }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Focus line for the daily reminder

    /// What to keep in mind on `date`, rotating day by day through the quarter goals, the
    /// month focus and the year goals so the reminder changes every day.
    func focusLines(for date: Date) -> [String] {
        var lines: [String] = []
        for g in goals(in: Period.quarter(date)) where !g.title.isEmpty { lines.append("هدف الربع: \(g.title)") }
        let m = month(Period.month(date))
        if !m.focus.isEmpty { lines.append("تركيز الشهر: \(m.focus)") }
        for g in goals(in: Period.month(date)) where !g.title.isEmpty { lines.append("هدف الشهر: \(g.title)") }
        for g in yearGoals(Period.year(date)) where !g.title.isEmpty { lines.append("\(g.area.label): \(g.title)") }
        if !data.goals.word.isEmpty { lines.append("كلمتك للسنة: \(data.goals.word)") }
        return lines
    }

    func focusLine(for date: Date) -> String? {
        let lines = focusLines(for: date)
        guard !lines.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return lines[day % lines.count]
    }
}
