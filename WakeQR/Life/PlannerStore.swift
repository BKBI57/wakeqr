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

    /// What the ring counts: the morning block + the social media steps + the gym (on gym days)
    /// + the 3 priorities + the extra tasks.
    func dayProgress(_ date: Date) -> (done: Int, total: Int) {
        let rec = day(date)
        var done = rec.morningDone ? 1 : 0, total = 1
        let social = planner.social
        total += social.count
        done += social.filter { rec.socialDone.contains($0.id) }.count
        if isGymDay(date) {
            total += 1
            if rec.gymDone { done += 1 }
        }
        for i in 0..<3 where !rec.top3[i].trimmingCharacters(in: .whitespaces).isEmpty {
            total += 1
            if rec.top3Done[i] { done += 1 }
        }
        let ts = tasks(on: date)
        total += ts.count
        done += ts.filter(\.done).count
        return (done, total)
    }

    /// 3.3: the fitness week follows the gym days (gym programs now live in another app).
    /// Evening texts the user wrote are kept; empty or starter ones become "جيم" or "راحة".
    static func applyGymDays(_ d: inout LifeData) {
        guard d.planner.fitnessVersion < 5 else { return }
        for wd in 1...7 {
            var p = d.week[wd - 1]
            let starter = p.evening.isEmpty || p.evening.hasPrefix("راحة")
            if starter { p.evening = d.planner.gymDays.contains(wd) ? "جيم" : "راحة" }
            p.gymWorkoutID = nil
            d.week[wd - 1] = p
        }
        d.planner.fitnessVersion = 5
    }

    // MARK: Social media

    func toggleSocial(_ id: UUID, on date: Date) {
        updateDay(date) { d in
            if let i = d.socialDone.firstIndex(of: id) { d.socialDone.remove(at: i) } else { d.socialDone.append(id) }
        }
    }

    func socialCount(on date: Date) -> Int {
        let rec = day(date)
        return planner.social.filter { rec.socialDone.contains($0.id) }.count
    }

    func socialComplete(on date: Date) -> Bool { !planner.social.isEmpty && socialCount(on: date) == planner.social.count }

    // MARK: Food and gym

    func isGymDay(_ date: Date) -> Bool { planner.gymDays.contains(Self.weekday(date)) }

    func toggleGym(on date: Date) { updateDay(date) { $0.gymDone.toggle() } }

    func setAteOut(_ on: Bool, excused: Bool = false, on date: Date) {
        updateDay(date) { $0.ateOut = on; $0.ateOutExcused = on && excused }
    }

    func weight(on date: Date) -> Double? { bodyEntry(on: date)?.weight }

    /// Meals out this week that count (an excused one doesn't).
    func outsideMeals(weekOf date: Date, upTo today: Date = Date()) -> Int {
        let limit = Self.key(today)
        return weekDates(date).filter { Self.key($0) <= limit && day($0).ateOut && !day($0).ateOutExcused }.count
    }

    func gymCount(weekOf date: Date) -> Int { weekDates(date).filter { day($0).gymDone }.count }

    // MARK: Priority times

    func setTop3Time(_ i: Int, start: Int, end: Int, on date: Date) {
        guard (0..<3).contains(i) else { return }
        updateDay(date) { $0.top3Start[i] = start; $0.top3End[i] = end }
    }

    func setTop3Note(_ i: Int, _ text: String, on date: Date) {
        guard (0..<3).contains(i) else { return }
        updateDay(date) { $0.top3Notes[i] = text }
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
        var socialSteps = 0, socialFullDays = 0
        var gym = 0, outside = 0
        var weightFirst: Double?, weightLast: Double?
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
            r.socialSteps += socialCount(on: d)
            if socialComplete(on: d) { r.socialFullDays += 1 }
            if rec.gymDone { r.gym += 1 }
            if rec.ateOut && !rec.ateOutExcused { r.outside += 1 }
            if let w = weight(on: d) {
                if r.weightFirst == nil { r.weightFirst = w }
                r.weightLast = w
            }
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
                     "روتين الصبح: \(rep.mornings)/7 (الأسبوع الماضي \(prev.mornings)/7)",
                     "سوشيال ميديا: \(rep.socialFullDays)/7 أيام كاملة · \(rep.socialSteps) خطوة",
                     "الجيم: \(rep.gym)/\(planner.gymDays.count) · أكل من برا: \(rep.outside)/\(planner.outsideMealsPerWeek)"]
        if let a = rep.weightFirst, let b = rep.weightLast {
            lines.append("الوزن: \(String(format: "%.1f", a)) ← \(String(format: "%.1f", b)) كغ")
        }
        if !r.socialFollowers.isEmpty || !r.socialViews.isEmpty || !r.socialPosts.isEmpty {
            lines.append("إحصائيات السوشيال: متابعين \(r.socialFollowers) · مشاهدات \(r.socialViews) · فيديوهات \(r.socialPosts)")
        }
        if !r.socialNotes.isEmpty { lines.append("ملاحظات السوشيال: \(r.socialNotes)") }
        if !r.areasNote.isEmpty { lines.append("ملاحظاتي: \(r.areasNote)") }
        if !rep.wins.isEmpty { lines += ["", "أهم الإنجازات:"] + rep.wins.prefix(10).map { "✓ \($0)" } }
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
