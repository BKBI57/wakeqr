import Foundation

// Data for the "My Dashboard" side of the app. Everything here is plain Codable values,
// saved as one JSON file by LifeStore. New fields must get a default in `init(from:)`
// so an older saved file still loads.

/// Editable daily targets and fixed body facts.
struct Targets: Codable, Equatable {
    var heightCm: Double = 182
    /// Shown until the first real weigh-in is logged.
    var referenceWeight: Double = 71
    var calories: Double = 2600
    var protein: Double = 130
    var carbs: Double = 350
    var fat: Double = 75
    var steps: Int = 10000
    var waterGlasses: Int = 8
}

/// One morning measurement. Any field may be missing.
struct BodyEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var day: String            // yyyy-MM-dd
    var weight: Double?
    var waist: Double?
    var steps: Int?
}

enum ActivityKind: String, Codable, CaseIterable {
    case normal, wake, weigh, morningWorkout, gym, meal
}

/// One block of the daily routine. A template lives in `LifeData.routine` and appears on
/// the weekdays it lists (empty = every day). A one-off lives in a single DayRecord.
struct Activity: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var minute: Int                 // minutes after midnight
    var duration: Int = 15          // minutes
    var details: String = ""
    var icon: String = "circle"     // SF Symbol name
    var imageFile: String?
    var reminder: Bool = false
    var weekdays: [Int] = []        // 1 = Sunday … 7 = Saturday; empty = every day
    var kind: ActivityKind = .normal

    var timeText: String { String(format: "%02d:%02d", minute / 60, minute % 60) }
}

enum Priority: Int, Codable, CaseIterable, Comparable {
    case low = 0, medium = 1, high = 2
    static func < (a: Priority, b: Priority) -> Bool { a.rawValue < b.rawValue }
    var label: String { ["عادي", "مهم", "مهم جدًا"][rawValue] }
}

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var day: String
    var priority: Priority = .medium
    var done = false
    /// Expected time in minutes (nil = not set).
    var minutes: Int?
    /// How many times it was moved to the next day.
    var postponed = 0
}

extension TaskItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        day = try c.decodeIfPresent(String.self, forKey: .day) ?? ""
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .medium
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes)
        postponed = try c.decodeIfPresent(Int.self, forKey: .postponed) ?? 0
    }
}

// MARK: Nutrition

enum MealSlot: String, Codable, CaseIterable, Identifiable {
    case breakfast, snack1, lunch, snack2, dinner
    var id: String { rawValue }
    var label: String {
        switch self {
        case .breakfast: "الفطور"
        case .snack1: "سناك ١"
        case .lunch: "الغدا"
        case .snack2: "سناك ٢"
        case .dinner: "العشا"
        }
    }
    var icon: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .snack1, .snack2: "carrot.fill"
        case .lunch: "fork.knife"
        case .dinner: "moon.stars.fill"
        }
    }
}

/// A food with its values per 100 g; totals follow the grams automatically.
struct FoodItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var grams: Double = 100
    var kcal100: Double = 0
    var protein100: Double = 0
    var carbs100: Double = 0
    var fat100: Double = 0
    var imageFile: String?

    var kcal: Double { kcal100 * grams / 100 }
    var protein: Double { protein100 * grams / 100 }
    var carbs: Double { carbs100 * grams / 100 }
    var fat: Double { fat100 * grams / 100 }

    /// Same food, fresh id (for copying into a meal).
    func copy() -> FoodItem { var c = self; c.id = UUID(); return c }
}

struct Macros: Equatable {
    var kcal = 0.0, protein = 0.0, carbs = 0.0, fat = 0.0
    static func of(_ items: [FoodItem]) -> Macros {
        items.reduce(into: Macros()) { m, f in
            m.kcal += f.kcal; m.protein += f.protein; m.carbs += f.carbs; m.fat += f.fat
        }
    }
}

struct MealTemplate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var items: [FoodItem]
}

// MARK: Gym

struct Exercise: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var sets: Int = 3
    var reps: Int = 10
    var weight: Double = 0          // planned working weight (kg)
    var restSeconds: Int = 90
    var notes: String = ""
    var icon: String = "dumbbell.fill"
    var imageFile: String?
}

struct Workout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var exercises: [Exercise] = []
}

struct SetLog: Codable, Equatable {
    var weight: Double
    var reps: Int
}

/// What was actually lifted for one exercise on one day.
struct ExerciseLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var day: String
    var exerciseID: UUID
    var sets: [SetLog]

    var topWeight: Double { sets.map(\.weight).max() ?? 0 }
    var volume: Double { sets.reduce(0) { $0 + $1.weight * Double($1.reps) } }
}

// MARK: Week and day

/// One food in the weekly meal plan. Only name and grams: the values come from the saved
/// food with the same name, so filling a label in once fixes every planned day.
struct PlannedFood: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var grams: Double
}

/// The recurring plan for one weekday.
struct WeekdayPlan: Codable, Equatable {
    var morningWorkout = ""
    var gymWorkoutID: UUID?
    var recovery = ""
    var nutrition = ""
    var priorities = ""
    /// The evening session in plain words (empty = the gym program's name, or rest).
    var evening = ""
    /// MealSlot.rawValue -> planned foods.
    var meals: [String: [PlannedFood]] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        morningWorkout = try c.decodeIfPresent(String.self, forKey: .morningWorkout) ?? ""
        gymWorkoutID = try c.decodeIfPresent(UUID.self, forKey: .gymWorkoutID)
        recovery = try c.decodeIfPresent(String.self, forKey: .recovery) ?? ""
        nutrition = try c.decodeIfPresent(String.self, forKey: .nutrition) ?? ""
        priorities = try c.decodeIfPresent(String.self, forKey: .priorities) ?? ""
        evening = try c.decodeIfPresent(String.self, forKey: .evening) ?? ""
        meals = try c.decodeIfPresent([String: [PlannedFood]].self, forKey: .meals) ?? [:]
    }
}

/// Everything specific to one calendar day: status, one-off changes, food, water.
struct DayRecord: Codable, Equatable {
    var done: [UUID] = []
    var skipped: [UUID] = []
    /// Routine templates removed for this day only.
    var hidden: [UUID] = []
    /// One-off activities for this day only.
    var extras: [Activity] = []
    /// Temporary changes to the weekly plan (nil = follow the week).
    var morningWorkout: String?
    var gymWorkoutID: UUID?
    var gymOff = false
    var meals: [String: [FoodItem]] = [:]
    var water = 0
    var note = ""
    /// The day's three priorities (goals planner) and which of them are done.
    var top3: [String] = ["", "", ""]
    var top3Done: [Bool] = [false, false, false]
    /// Expected minutes for each priority (0 = not set).
    var top3Minutes: [Int] = [0, 0, 0]
    /// Set = chosen for this day (uni or not, a holiday…); nil = follow the week.
    var kind: DayKind?
    /// The morning routine (6:00–8:30) ticked as one block.
    var morningDone = false
    /// Optional morning steps added for this day only (e.g. a shower).
    var morningAdded: [UUID] = []
    /// The rough plan written in the morning: "what I'll do today".
    var plan = ""
    /// Periods of the day marked done, and what to do in a period today (periodID -> text).
    var periodDone: [UUID] = []
    var periodText: [String: String] = [:]
    /// A note and a time window (minutes after midnight, -1 = none) for each priority.
    var top3Notes: [String] = ["", "", ""]
    var top3Start: [Int] = [-1, -1, -1]
    var top3End: [Int] = [-1, -1, -1]
    /// Social media steps ticked today.
    var socialDone: [UUID] = []
    /// Food and gym: went to the gym, ate out (and whether there was a real excuse).
    var gymDone = false
    var ateOut = false
    var ateOutExcused = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        done = try c.decodeIfPresent([UUID].self, forKey: .done) ?? []
        skipped = try c.decodeIfPresent([UUID].self, forKey: .skipped) ?? []
        hidden = try c.decodeIfPresent([UUID].self, forKey: .hidden) ?? []
        extras = try c.decodeIfPresent([Activity].self, forKey: .extras) ?? []
        morningWorkout = try c.decodeIfPresent(String.self, forKey: .morningWorkout)
        gymWorkoutID = try c.decodeIfPresent(UUID.self, forKey: .gymWorkoutID)
        gymOff = try c.decodeIfPresent(Bool.self, forKey: .gymOff) ?? false
        meals = try c.decodeIfPresent([String: [FoodItem]].self, forKey: .meals) ?? [:]
        water = try c.decodeIfPresent(Int.self, forKey: .water) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        top3 = try c.decodeIfPresent([String].self, forKey: .top3) ?? ["", "", ""]
        top3Done = try c.decodeIfPresent([Bool].self, forKey: .top3Done) ?? [false, false, false]
        top3Minutes = try c.decodeIfPresent([Int].self, forKey: .top3Minutes) ?? [0, 0, 0]
        kind = try c.decodeIfPresent(DayKind.self, forKey: .kind)
        morningDone = try c.decodeIfPresent(Bool.self, forKey: .morningDone) ?? false
        morningAdded = try c.decodeIfPresent([UUID].self, forKey: .morningAdded) ?? []
        plan = try c.decodeIfPresent(String.self, forKey: .plan) ?? ""
        periodDone = try c.decodeIfPresent([UUID].self, forKey: .periodDone) ?? []
        periodText = try c.decodeIfPresent([String: String].self, forKey: .periodText) ?? [:]
        top3Notes = try c.decodeIfPresent([String].self, forKey: .top3Notes) ?? ["", "", ""]
        top3Start = try c.decodeIfPresent([Int].self, forKey: .top3Start) ?? [-1, -1, -1]
        top3End = try c.decodeIfPresent([Int].self, forKey: .top3End) ?? [-1, -1, -1]
        socialDone = try c.decodeIfPresent([UUID].self, forKey: .socialDone) ?? []
        gymDone = try c.decodeIfPresent(Bool.self, forKey: .gymDone) ?? false
        ateOut = try c.decodeIfPresent(Bool.self, forKey: .ateOut) ?? false
        ateOutExcused = try c.decodeIfPresent(Bool.self, forKey: .ateOutExcused) ?? false
        while top3Notes.count < 3 { top3Notes.append("") }
        while top3Start.count < 3 { top3Start.append(-1) }
        while top3End.count < 3 { top3End.append(-1) }
        while top3Minutes.count < 3 { top3Minutes.append(0) }
        while top3.count < 3 { top3.append("") }
        while top3Done.count < 3 { top3Done.append(false) }
    }
}

/// The whole saved file.
struct LifeData: Codable, Equatable {
    var targets = Targets()
    var body: [BodyEntry] = []
    var routine: [Activity] = []
    var tasks: [TaskItem] = []
    var week: [WeekdayPlan] = Array(repeating: WeekdayPlan(), count: 7)   // index 0 = Sunday
    var days: [String: DayRecord] = [:]
    var foodLibrary: [FoodItem] = []
    var mealTemplates: [MealTemplate] = []
    var workouts: [Workout] = []
    var exerciseLogs: [ExerciseLog] = []
    var liked: [String] = []
    var disliked: [String] = []
    var mergeSnackWithBreakfast = false
    /// true once the starter weekly meal plan has been added (also for files from 2.0).
    var mealPlanSeeded = false
    /// The goals planner (vision, yearly/quarterly/monthly goals, habits, reviews).
    var goals = GoalsData()
    /// 3 once the long starter routine of 2.x has been swapped for the short one.
    var routineVersion = 0
    /// Morning routine, day periods, day kinds, reminders and project check-ins.
    var planner = PlannerSettings()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        targets = try c.decodeIfPresent(Targets.self, forKey: .targets) ?? Targets()
        body = try c.decodeIfPresent([BodyEntry].self, forKey: .body) ?? []
        routine = try c.decodeIfPresent([Activity].self, forKey: .routine) ?? []
        tasks = try c.decodeIfPresent([TaskItem].self, forKey: .tasks) ?? []
        week = try c.decodeIfPresent([WeekdayPlan].self, forKey: .week) ?? Array(repeating: WeekdayPlan(), count: 7)
        if week.count != 7 { week = Array(repeating: WeekdayPlan(), count: 7) }
        days = try c.decodeIfPresent([String: DayRecord].self, forKey: .days) ?? [:]
        foodLibrary = try c.decodeIfPresent([FoodItem].self, forKey: .foodLibrary) ?? []
        mealTemplates = try c.decodeIfPresent([MealTemplate].self, forKey: .mealTemplates) ?? []
        workouts = try c.decodeIfPresent([Workout].self, forKey: .workouts) ?? []
        exerciseLogs = try c.decodeIfPresent([ExerciseLog].self, forKey: .exerciseLogs) ?? []
        liked = try c.decodeIfPresent([String].self, forKey: .liked) ?? []
        disliked = try c.decodeIfPresent([String].self, forKey: .disliked) ?? []
        mergeSnackWithBreakfast = try c.decodeIfPresent(Bool.self, forKey: .mergeSnackWithBreakfast) ?? false
        mealPlanSeeded = try c.decodeIfPresent(Bool.self, forKey: .mealPlanSeeded) ?? false
        goals = try c.decodeIfPresent(GoalsData.self, forKey: .goals) ?? GoalsData()
        routineVersion = try c.decodeIfPresent(Int.self, forKey: .routineVersion) ?? 0
        planner = try c.decodeIfPresent(PlannerSettings.self, forKey: .planner) ?? PlannerSettings()
    }
}
