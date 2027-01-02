import Foundation
import SwiftUI

/// Owns the dashboard data and saves it to disk on every change.
/// Separate from AppModel on purpose: the alarm never depends on any of this.
@MainActor
final class LifeStore: ObservableObject {

    @Published var data: LifeData {
        didSet { if data != oldValue { save() } }
    }

    private let fileURL: URL

    init(fileURL: URL = LifeStore.defaultURL) {
        self.fileURL = fileURL
        if let raw = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(LifeData.self, from: raw) {
            data = decoded
        } else {
            data = LifeStore.starterData()
        }
        // Files saved by 2.0 get the weekly meal plan once.
        if !data.mealPlanSeeded { LifeStore.applyStarterMealPlan(&data); save() }
        // Older files: an unedited starter routine is cleared once (4.0 starts empty).
        if data.routineVersion < 4 { LifeStore.applyEmptyRoutine(&data); save() }
        if data.planner.fitnessVersion < 5 { LifeStore.applyGymDays(&data); save() }
        // Write the starter file once so the first launch persists too.
        if !FileManager.default.fileExists(atPath: fileURL.path) { save() }
    }

    nonisolated static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("life.json")
    }

    func save() {
        do {
            let raw = try JSONEncoder().encode(data)
            try raw.write(to: fileURL, options: .atomic)
        } catch {
            print("LifeStore save failed: \(error)")
        }
    }

    // MARK: Dates

    static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(_ date: Date) -> String { keyFormatter.string(from: date) }
    static func date(_ key: String) -> Date { keyFormatter.date(from: key) ?? Date() }
    static func weekday(_ date: Date) -> Int { Calendar.current.component(.weekday, from: date) }

    static let weekdayNames = ["الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
    static func weekdayName(_ wd: Int) -> String { weekdayNames[(wd - 1 + 7) % 7] }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "ar")))
    }

    func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "اليوم" }
        if cal.isDateInTomorrow(date) { return "بكرا" }
        if cal.isDateInYesterday(date) { return "مبارح" }
        return "\(Self.weekdayName(Self.weekday(date))) \(Self.shortDate(date))"
    }

    // MARK: Day records

    func day(_ date: Date) -> DayRecord { data.days[Self.key(date)] ?? DayRecord() }

    func updateDay(_ date: Date, _ change: (inout DayRecord) -> Void) {
        let k = Self.key(date)
        var d = data.days[k] ?? DayRecord()
        change(&d)
        data.days[k] = d
    }

    // MARK: Routine

    /// The routine as it applies to one date: weekly templates for that weekday, minus the ones
    /// hidden for that day, plus one-offs; the gym block only on days that have a gym workout.
    func timeline(for date: Date) -> [Activity] {
        let wd = Self.weekday(date)
        let rec = day(date)
        let hasGym = isGymDay(date)
        var list = data.routine.filter { a in
            (a.weekdays.isEmpty || a.weekdays.contains(wd)) && !rec.hidden.contains(a.id)
                && (a.kind != .gym || hasGym)
        }
        list += rec.extras
        let order = Dictionary(uniqueKeysWithValues: data.routine.enumerated().map { ($1.id, $0) })
        return list.sorted { a, b in
            a.minute != b.minute ? a.minute < b.minute : (order[a.id] ?? .max) < (order[b.id] ?? .max)
        }
    }

    func isDone(_ a: Activity, on date: Date) -> Bool { day(date).done.contains(a.id) }
    func isSkipped(_ a: Activity, on date: Date) -> Bool { day(date).skipped.contains(a.id) }

    func toggleDone(_ a: Activity, on date: Date) {
        updateDay(date) { d in
            d.skipped.removeAll { $0 == a.id }
            if d.done.contains(a.id) { d.done.removeAll { $0 == a.id } } else { d.done.append(a.id) }
        }
    }

    func toggleSkip(_ a: Activity, on date: Date) {
        updateDay(date) { d in
            d.done.removeAll { $0 == a.id }
            if d.skipped.contains(a.id) { d.skipped.removeAll { $0 == a.id } } else { d.skipped.append(a.id) }
        }
    }

    func isExtra(_ a: Activity, on date: Date) -> Bool { day(date).extras.contains { $0.id == a.id } }

    /// Saves an edited activity where it already lives (weekly template or one-off on `date`).
    /// A new one becomes a one-off on `date` when `oneOff`, otherwise a weekly template.
    func saveActivity(_ a: Activity, on date: Date, oneOff: Bool) {
        if let i = data.routine.firstIndex(where: { $0.id == a.id }) {
            data.routine[i] = a
        } else if isExtra(a, on: date) || oneOff {
            updateDay(date) { d in
                if let j = d.extras.firstIndex(where: { $0.id == a.id }) { d.extras[j] = a } else { d.extras.append(a) }
            }
        } else {
            data.routine.append(a)
        }
    }

    /// Remove from this day only (template) or delete a one-off.
    func removeActivity(_ a: Activity, on date: Date) {
        updateDay(date) { d in
            if let j = d.extras.firstIndex(where: { $0.id == a.id }) { d.extras.remove(at: j) } else { d.hidden.append(a.id) }
        }
    }

    func deleteTemplate(_ a: Activity) {
        data.routine.removeAll { $0.id == a.id }
    }

    func completion(on date: Date) -> (done: Int, total: Int) {
        let list = timeline(for: date)
        let rec = day(date)
        let counted = list.filter { !rec.skipped.contains($0.id) }
        return (counted.filter { rec.done.contains($0.id) }.count, counted.count)
    }

    // MARK: Weekly plan

    func weekPlan(_ wd: Int) -> WeekdayPlan { data.week[(wd - 1 + 7) % 7] }

    func setWeekPlan(_ wd: Int, _ plan: WeekdayPlan) { data.week[(wd - 1 + 7) % 7] = plan }

    func morningWorkout(for date: Date) -> String {
        day(date).morningWorkout ?? weekPlan(Self.weekday(date)).morningWorkout
    }

    func gymWorkout(for date: Date) -> Workout? {
        let rec = day(date)
        if rec.gymOff { return nil }
        let id = rec.gymWorkoutID ?? weekPlan(Self.weekday(date)).gymWorkoutID
        return data.workouts.first { $0.id == id }
    }

    func workout(_ id: UUID?) -> Workout? { data.workouts.first { $0.id == id } }

    /// The evening session for a weekday in plain words.
    func eveningText(_ wd: Int) -> String {
        let p = weekPlan(wd)
        if !p.evening.isEmpty { return p.evening }
        return data.planner.gymDays.contains(wd) ? "جيم" : "راحة"
    }

    // MARK: Tasks

    func tasks(on date: Date) -> [TaskItem] {
        let k = Self.key(date)
        return data.tasks.filter { $0.day == k }
            .sorted { $0.done != $1.done ? !$0.done : $0.priority > $1.priority }
    }

    func addTask(_ title: String, priority: Priority, on date: Date) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        data.tasks.append(TaskItem(title: t, day: Self.key(date), priority: priority))
    }

    func toggleTask(_ t: TaskItem) {
        if let i = data.tasks.firstIndex(where: { $0.id == t.id }) { data.tasks[i].done.toggle() }
    }

    func deleteTask(_ t: TaskItem) { data.tasks.removeAll { $0.id == t.id } }

    /// Unfinished tasks from earlier days, so nothing silently disappears.
    func overdueTasks(before date: Date) -> [TaskItem] {
        let k = Self.key(date)
        return data.tasks.filter { !$0.done && $0.day < k }
    }

    func moveTask(_ t: TaskItem, to date: Date) {
        if let i = data.tasks.firstIndex(where: { $0.id == t.id }) { data.tasks[i].day = Self.key(date) }
    }

    // MARK: Body

    var sortedBody: [BodyEntry] { data.body.sorted { $0.day < $1.day } }

    func bodyEntry(on date: Date) -> BodyEntry? { data.body.first { $0.day == Self.key(date) } }

    func setBody(on date: Date, weight: Double?? = nil, waist: Double?? = nil, steps: Int?? = nil) {
        let k = Self.key(date)
        var e = data.body.first { $0.day == k } ?? BodyEntry(day: k)
        if let weight { e.weight = weight }
        if let waist { e.waist = waist }
        if let steps { e.steps = steps }
        data.body.removeAll { $0.day == k }
        if e.weight != nil || e.waist != nil || e.steps != nil { data.body.append(e) }
    }

    func deleteBody(_ e: BodyEntry) { data.body.removeAll { $0.id == e.id } }

    /// Latest logged weight, else the reference weight.
    var currentWeight: (value: Double, logged: Bool) {
        if let w = sortedBody.last(where: { $0.weight != nil })?.weight { return (w, true) }
        return (data.targets.referenceWeight, false)
    }

    /// Latest value and the change from the entry before it.
    func latestAndChange(_ value: (BodyEntry) -> Double?) -> (Double, Double?)? {
        let vals = sortedBody.compactMap(value)
        guard let last = vals.last else { return nil }
        return (last, vals.count > 1 ? last - vals[vals.count - 2] : nil)
    }

    /// Average weight over the 7 days ending at `date` (only days with a weigh-in).
    func weeklyAverage(endingAt date: Date) -> Double? {
        let end = Self.key(date)
        let start = Self.key(Calendar.current.date(byAdding: .day, value: -6, to: date) ?? date)
        let ws = data.body.filter { $0.day >= start && $0.day <= end }.compactMap(\.weight)
        return ws.isEmpty ? nil : ws.reduce(0, +) / Double(ws.count)
    }

    // MARK: Nutrition

    func visibleSlots() -> [MealSlot] {
        data.mergeSnackWithBreakfast ? MealSlot.allCases.filter { $0 != .snack1 } : MealSlot.allCases
    }

    func meal(_ slot: MealSlot, on date: Date) -> [FoodItem] { day(date).meals[slot.rawValue] ?? [] }

    func setMeal(_ slot: MealSlot, on date: Date, _ items: [FoodItem]) {
        updateDay(date) { $0.meals[slot.rawValue] = items }
    }

    func addFood(_ f: FoodItem, to slot: MealSlot, on date: Date) {
        updateDay(date) { $0.meals[slot.rawValue, default: []].append(f.copy()) }
    }

    // MARK: Weekly meal plan

    func plannedFoods(_ slot: MealSlot, weekday wd: Int) -> [PlannedFood] {
        weekPlan(wd).meals[slot.rawValue] ?? []
    }

    func setPlannedFoods(_ slot: MealSlot, weekday wd: Int, _ foods: [PlannedFood]) {
        data.week[(wd - 1 + 7) % 7].meals[slot.rawValue] = foods
    }

    /// The planned meal for that date as real food items (values from the saved food of the same name).
    func plannedMeal(_ slot: MealSlot, on date: Date) -> [FoodItem] {
        plannedFoods(slot, weekday: Self.weekday(date)).map { p in
            var f = data.foodLibrary.first { $0.name == p.name }?.copy() ?? FoodItem(name: p.name)
            f.grams = p.grams
            return f
        }
    }

    /// "I ate the plan": copies the planned foods into that day's log.
    func logPlannedMeal(_ slot: MealSlot, on date: Date) {
        setMeal(slot, on: date, meal(slot, on: date) + plannedMeal(slot, on: date))
    }

    /// Saved foods that still have no values (so the plan shows 0 kcal for them).
    var foodsMissingValues: [FoodItem] {
        data.foodLibrary.filter { $0.kcal100 == 0 && $0.protein100 == 0 && $0.carbs100 == 0 && $0.fat100 == 0 && !$0.name.contains("كرياتين") }
    }

    func macros(on date: Date) -> Macros { Macros.of(day(date).meals.values.flatMap { $0 }) }

    /// Puts a copy of the most recent earlier non-empty version of this meal into `date`.
    @discardableResult
    func copyPreviousMeal(_ slot: MealSlot, to date: Date) -> Bool {
        let k = Self.key(date)
        let earlier = data.days.keys.filter { $0 < k }.sorted(by: >)
        for e in earlier {
            if let items = data.days[e]?.meals[slot.rawValue], !items.isEmpty {
                setMeal(slot, on: date, meal(slot, on: date) + items.map { $0.copy() })
                return true
            }
        }
        return false
    }

    func saveTemplate(name: String, items: [FoodItem]) {
        guard !items.isEmpty else { return }
        data.mealTemplates.append(MealTemplate(name: name, items: items.map { $0.copy() }))
    }

    func saveToLibrary(_ f: FoodItem) {
        if let i = data.foodLibrary.firstIndex(where: { $0.name == f.name }) {
            data.foodLibrary[i] = f
        } else {
            data.foodLibrary.append(f.copy())
        }
    }

    /// The disliked word this food name contains, if any.
    func dislikedMatch(_ name: String) -> String? {
        data.disliked.first { !$0.isEmpty && name.localizedCaseInsensitiveContains($0) }
    }

    /// Days in the last `n` (ending yesterday) with food logged and calories within ±10% of target.
    func nutritionConsistency(lastDays n: Int = 14, endingAt date: Date = Date()) -> (hit: Int, logged: Int) {
        var hit = 0, logged = 0
        for i in 1...n {
            guard let d = Calendar.current.date(byAdding: .day, value: -i, to: date) else { continue }
            let m = macros(on: d)
            guard m.kcal > 0 else { continue }
            logged += 1
            if abs(m.kcal - data.targets.calories) <= data.targets.calories * 0.1 { hit += 1 }
        }
        return (hit, logged)
    }

    // MARK: Gym

    func logs(for exerciseID: UUID) -> [ExerciseLog] {
        data.exerciseLogs.filter { $0.exerciseID == exerciseID }.sorted { $0.day < $1.day }
    }

    func log(for exerciseID: UUID, on date: Date) -> ExerciseLog? {
        data.exerciseLogs.first { $0.exerciseID == exerciseID && $0.day == Self.key(date) }
    }

    /// The last session before `date`.
    func previousLog(for exerciseID: UUID, before date: Date) -> ExerciseLog? {
        let k = Self.key(date)
        return logs(for: exerciseID).last { $0.day < k }
    }

    func saveLog(exerciseID: UUID, on date: Date, sets: [SetLog]) {
        let k = Self.key(date)
        data.exerciseLogs.removeAll { $0.exerciseID == exerciseID && $0.day == k }
        let real = sets.filter { $0.reps > 0 }
        if !real.isEmpty { data.exerciseLogs.append(ExerciseLog(day: k, exerciseID: exerciseID, sets: real)) }
    }

    /// Never changes the plan by itself: only says when an increase looks earned.
    static func overloadSuggestion(exercise: Exercise, last: ExerciseLog?) -> String? {
        guard let last, last.sets.count >= exercise.sets else { return nil }
        let working = last.sets.prefix(exercise.sets)
        guard working.allSatisfy({ $0.reps >= exercise.reps }) else { return nil }
        let w = working.map(\.weight).min() ?? 0
        let step = w >= 40 ? 2.5 : 1.0
        return "آخر مرة كمّلت كل المجموعات (\(exercise.sets)×\(exercise.reps)) على \(fmt(w)) كغ. إذا التكنيك كان نظيف، ممكن تجرّب \(fmt(w + step)) كغ."
    }

    func updateWorkout(_ w: Workout) {
        if let i = data.workouts.firstIndex(where: { $0.id == w.id }) { data.workouts[i] = w } else { data.workouts.append(w) }
    }

    func deleteWorkout(_ w: Workout) {
        data.workouts.removeAll { $0.id == w.id }
        for i in data.week.indices where data.week[i].gymWorkoutID == w.id { data.week[i].gymWorkoutID = nil }
    }

    func exercise(_ id: UUID) -> Exercise? {
        for w in data.workouts { if let e = w.exercises.first(where: { $0.id == id }) { return e } }
        return nil
    }
}

/// "71", "72.5" — no trailing zeros.
func fmt(_ v: Double, _ digits: Int = 1) -> String {
    v.formatted(.number.precision(.fractionLength(0...digits)).locale(Locale(identifier: "en")))
}
