import Foundation

/// The three layers of «يومي»: the morning routine, the day's execution, and the week.
extension LifeStore {

    // MARK: Day kind

    var planner: PlannerSettings {
        get { data.planner }
        set { data.planner = newValue }
    }

    func isHoliday(_ date: Date) -> Bool { planner.holidays.contains(Self.key(date)) }

    /// A possible university day whose answer ("دوام ولا لا؟") hasn't been given yet.
    func needsUniAnswer(_ date: Date) -> Bool {
        day(date).kind == nil && !isHoliday(date) && !planner.studyMode
            && planner.uniDays.contains(Self.weekday(date))
    }

    /// Chosen for the day > holiday > exam season > possible uni day (until answered) > work.
    func dayKind(_ date: Date) -> DayKind {
        if let k = day(date).kind { return k }
        if isHoliday(date) { return .off }
        if planner.studyMode { return .study }
        if planner.uniDays.contains(Self.weekday(date)) { return .university }
        return .work
    }

    func setDayKind(_ kind: DayKind?, on date: Date) { updateDay(date) { $0.kind = kind } }

    func periods(_ kind: DayKind) -> [DayPeriod] {
        (planner.periods[kind.rawValue] ?? PlannerSettings.defaultPeriods[kind.rawValue] ?? []).sorted { $0.start < $1.start }
    }

    func periods(on date: Date) -> [DayPeriod] { periods(dayKind(date)) }

    // MARK: Layer 1: morning

    /// The morning steps for a day with their start times; optional steps only if added that day.
    func morningSteps(on date: Date) -> [(step: MorningStep, start: Int)] {
        let added = day(date).morningAdded
        var t = planner.morningStart
        var out: [(MorningStep, Int)] = []
        for s in planner.morning where !s.optional || added.contains(s.id) {
            out.append((s, t))
            t += s.minutes
        }
        return out
    }

    func morningEnd(on date: Date) -> Int {
        morningSteps(on: date).reduce(planner.morningStart) { $0 + $1.step.minutes }
    }

    func optionalMorning(notAddedOn date: Date) -> [MorningStep] {
        planner.morning.filter { $0.optional && !day(date).morningAdded.contains($0.id) }
    }

    func toggleMorningExtra(_ id: UUID, on date: Date) {
        updateDay(date) { d in
            if let i = d.morningAdded.firstIndex(of: id) { d.morningAdded.remove(at: i) } else { d.morningAdded.append(id) }
        }
    }

    /// The part of a step that changes with the day: the workout, the breakfast.
    func morningDetail(_ s: MorningStep, on date: Date) -> String {
        switch s.source {
        case "fitness":
            let w = morningWorkout(for: date)
            return w.isEmpty ? s.details : "حركة اليوم: \(w)"
        case "breakfast":
            let foods = weekPlan(Self.weekday(date)).meals[MealSlot.breakfast.rawValue] ?? []
            return foods.isEmpty ? s.details : "فطور اليوم: " + foods.map(\.name).joined(separator: "، ")
        default:
            return s.details
        }
    }

    func toggleMorning(on date: Date) { updateDay(date) { $0.morningDone.toggle() } }

    /// Consecutive mornings done, counting back from today (today counts only once ticked).
    func morningStreak(until date: Date) -> Int {
        let cal = Calendar.current
        var d = cal.startOfDay(for: date)
        if !day(d).morningDone { d = cal.date(byAdding: .day, value: -1, to: d) ?? d }
        var n = 0
        while day(d).morningDone, n < 400 {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d
        }
        return n
    }

    // MARK: Layer 2: execution

    func setTop3Minutes(_ i: Int, _ m: Int, on date: Date) {
        guard (0..<3).contains(i) else { return }
        updateDay(date) { $0.top3Minutes[i] = m }
    }

    func addTask(_ title: String, minutes: Int?, on date: Date) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        data.tasks.append(TaskItem(title: t, day: Self.key(date), minutes: minutes))
    }

    func setTaskMinutes(_ t: TaskItem, _ m: Int?) {
        if let i = data.tasks.firstIndex(where: { $0.id == t.id }) { data.tasks[i].minutes = m }
    }

    private func nextDay(_ date: Date) -> Date { Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date }

    func postponeTask(_ t: TaskItem, from date: Date) {
        guard let i = data.tasks.firstIndex(where: { $0.id == t.id }) else { return }
        data.tasks[i].day = Self.key(nextDay(date))
        data.tasks[i].postponed += 1
    }

    /// A priority moves to tomorrow: into a free priority slot, otherwise as an important task.
    func postponeTop3(_ i: Int, from date: Date) {
        let rec = day(date)
        let text = rec.top3[i].trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !rec.top3Done[i] else { return }
        let tomorrow = nextDay(date)
        if let free = day(tomorrow).top3.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            updateDay(tomorrow) { $0.top3[free] = text; $0.top3Minutes[free] = rec.top3Minutes[i] }
        } else {
            var task = TaskItem(title: text, day: Self.key(tomorrow), priority: .high)
            task.minutes = rec.top3Minutes[i] > 0 ? rec.top3Minutes[i] : nil
            task.postponed = 1
            data.tasks.append(task)
        }
        updateDay(date) { $0.top3[i] = ""; $0.top3Minutes[i] = 0 }
    }

    /// Unfinished priorities and tasks of a day.
    func unfinishedCount(on date: Date) -> Int {
        let rec = day(date)
        let p = (0..<3).filter { !rec.top3[$0].trimmingCharacters(in: .whitespaces).isEmpty && !rec.top3Done[$0] }.count
        return p + tasks(on: date).filter { !$0.done }.count
    }

    func postponeAllUnfinished(from date: Date) {
        for i in 0..<3 { postponeTop3(i, from: date) }
        for t in tasks(on: date) where !t.done { postponeTask(t, from: date) }
    }

    /// Expected minutes of everything planned for the day, and of what's done.
    func plannedMinutes(on date: Date) -> (total: Int, done: Int) {
        let rec = day(date)
        var total = 0, done = 0
        for i in 0..<3 where !rec.top3[i].trimmingCharacters(in: .whitespaces).isEmpty {
            total += rec.top3Minutes[i]
            if rec.top3Done[i] { done += rec.top3Minutes[i] }
        }
        for t in tasks(on: date) {
            total += t.minutes ?? 0
            if t.done { done += t.minutes ?? 0 }
        }
        return (total, done)
    }

    // MARK: Periods

    func periodPlan(_ p: DayPeriod, on date: Date) -> String {
        if let t = day(date).periodText[p.id.uuidString], !t.isEmpty { return t }
        if let t = planner.weekPlan["\(Self.weekday(date))|\(p.id.uuidString)"], !t.isEmpty { return t }
        return p.fromFitness ? eveningText(Self.weekday(date)) : ""
    }

    func setPeriodPlan(_ text: String, _ p: DayPeriod, on date: Date, everyWeek: Bool) {
        if everyWeek {
            planner.weekPlan["\(Self.weekday(date))|\(p.id.uuidString)"] = text
            updateDay(date) { $0.periodText[p.id.uuidString] = nil }
        } else {
            updateDay(date) { $0.periodText[p.id.uuidString] = text }
        }
    }

    func togglePeriod(_ p: DayPeriod, on date: Date) {
        updateDay(date) { d in
            if let i = d.periodDone.firstIndex(of: p.id) { d.periodDone.remove(at: i) } else { d.periodDone.append(p.id) }
        }
    }

    // MARK: The day's ring

    /// What the ring counts: the morning block + the 3 priorities + the tasks + the day's periods.
    func dayProgress(_ date: Date) -> (done: Int, total: Int) {
        let rec = day(date)
        var done = rec.morningDone ? 1 : 0, total = 1
        for i in 0..<3 where !rec.top3[i].trimmingCharacters(in: .whitespaces).isEmpty {
            total += 1
            if rec.top3Done[i] { done += 1 }
        }
        let ts = tasks(on: date)
        total += ts.count
        done += ts.filter(\.done).count
        let ps = periods(on: date)
        total += ps.count
        done += ps.filter { rec.periodDone.contains($0.id) }.count
        return (done, total)
    }

    // MARK: Projects (the quarter's goals)

    func checkIns(_ goal: UUID) -> [ProjectCheckIn] {
        planner.checkIns.filter { $0.goal == goal }.sorted { $0.day < $1.day }
    }

    /// Latest measured percent on or before `date`; before any check-in, the share of steps done.
    func projectPercent(_ g: Goal, on date: Date) -> Int {
        let k = Self.key(date)
        if let c = checkIns(g.id).last(where: { $0.day <= k }) { return c.percent }
        return checkIns(g.id).isEmpty ? Int((g.progress * 100).rounded()) : 0
    }

    /// Time to measure again: nothing in the last three days.
    func projectNeedsCheckIn(_ g: Goal, today: Date) -> Bool {
        guard let last = checkIns(g.id).last else { return true }
        let days = Calendar.current.dateComponents([.day], from: Self.date(last.day), to: Calendar.current.startOfDay(for: today)).day ?? 0
        return days >= 3
    }

    func addCheckIn(_ c: ProjectCheckIn) {
        planner.checkIns.removeAll { $0.goal == c.goal && $0.day == c.day }
        planner.checkIns.append(c)
    }

    // MARK: Layer 3: the week

    /// The planner week (7-day block from 1 January) that contains `date`.
    func weekStart(_ date: Date) -> Date { Planner.weekDays(date).first ?? Calendar.current.startOfDay(for: date) }

    func weekDates(_ date: Date) -> [Date] {
        let s = weekStart(date)
        return (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: s) }
    }

    struct WeekReport {
        var mornings = 0, days = 0
        var top3Done = 0, top3Set = 0
        var tasksDone = 0, tasksTotal = 0
        var minutesDone = 0
        var periodsDone = 0, periodsTotal = 0
        var wins: [String] = []
        var unfinished: [(title: String, postponed: Int)] = []

    }

    /// Numbers of a week; days after `upTo` (today) are left out.
    func weekReport(_ date: Date, upTo today: Date = Date()) -> WeekReport {
        var r = WeekReport()
        let limit = Self.key(today)
        for d in weekDates(date) where Self.key(d) <= limit {
            r.days += 1
            let rec = day(d)
            if rec.morningDone { r.mornings += 1 }
            for i in 0..<3 where !rec.top3[i].trimmingCharacters(in: .whitespaces).isEmpty {
                r.top3Set += 1
                if rec.top3Done[i] {
                    r.top3Done += 1
                    r.minutesDone += rec.top3Minutes[i]
                    r.wins.append(rec.top3[i])
                } else {
                    r.unfinished.append((rec.top3[i], 0))
                }
            }
            for t in tasks(on: d) {
                r.tasksTotal += 1
                if t.done {
                    r.tasksDone += 1
                    r.minutesDone += t.minutes ?? 0
                    r.wins.append(t.title)
                } else {
                    r.unfinished.append((t.title, t.postponed))
                }
            }
            let ps = periods(on: d)
            r.periodsTotal += ps.count
            r.periodsDone += ps.filter { rec.periodDone.contains($0.id) }.count
        }
        return r
    }

    func previousWeek(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: -7, to: weekStart(date)) ?? date
    }

    /// Reviews are kept by the week's first day.
    func review(for date: Date) -> WeeklyReview {
        data.goals.reviews[Self.key(weekStart(date))] ?? WeeklyReview()
    }

    func setReview(_ r: WeeklyReview, for date: Date) {
        data.goals.reviews[Self.key(weekStart(date))] = r
    }

    /// The improvement picked in last week's review, shown every day of this week.
    func improvement(for date: Date) -> String? {
        let r = review(for: previousWeek(date))
        let t = r.nextFocus.isEmpty ? r.change : r.nextFocus
        return t.isEmpty ? nil : t
    }

    /// The week as plain text, to share with a friend or paste to Claude.
    func weekSummaryText(_ date: Date, upTo today: Date = Date()) -> String {
        let days = weekDates(date)
        let rep = weekReport(date, upTo: today)
        let prev = weekReport(previousWeek(date), upTo: previousWeek(date).addingTimeInterval(6 * 86400))
        let r = review(for: date)
        func d(_ x: Date) -> String { x.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "ar"))) }
        var lines = ["📋 مراجعة الأسبوع \(Planner.week(days[0])): \(d(days[0])) – \(d(days[6]))",
                     "روتين الصبح: \(rep.mornings)/\(max(rep.days, 1)) (الأسبوع الماضي \(prev.mornings))",
                     "الأولويات: \(rep.top3Done) من \(rep.top3Set) · المهام: \(rep.tasksDone) من \(rep.tasksTotal)",
                     "وقت الإنجاز: \(durationText(rep.minutesDone)) (الأسبوع الماضي \(durationText(prev.minutesDone)))"]
        if !rep.wins.isEmpty { lines += ["", "أهم الإنجازات:"] + rep.wins.prefix(10).map { "✓ \($0)" } }
        if !rep.unfinished.isEmpty {
            lines += ["", "ما خلص:"] + rep.unfinished.prefix(10).map { "✗ \($0.title)" + ($0.postponed > 0 ? " (تأجل \($0.postponed))" : "") }
        }
        let q = goals(in: Period.quarter(days[0]))
        if !q.isEmpty {
            lines += ["", "المشاريع:"]
            for g in q {
                let now = projectPercent(g, on: days[6]), before = projectPercent(g, on: previousWeek(date).addingTimeInterval(6 * 86400))
                lines.append("• \(g.title): \(now)٪ (\(now - before >= 0 ? "+" : "")\(now - before))")
            }
        }
        if !r.isEmpty {
            lines.append("")
            if r.score > 0 { lines.append("تقييمي: \(r.score)/10") }
            if !r.wins.isEmpty { lines.append("أنجزت: \(r.wins)") }
            if !r.missed.isEmpty { lines.append("فاتني: \(r.missed)" + (r.why.isEmpty ? "" : " — السبب: \(r.why)")) }
            if !r.change.isEmpty { lines.append("بغيّر: \(r.change)") }
            if !r.nextFocus.isEmpty { lines.append("أهم تحسين للأسبوع الجاي: \(r.nextFocus)") }
        }
        return lines.joined(separator: "\n")
    }
}
