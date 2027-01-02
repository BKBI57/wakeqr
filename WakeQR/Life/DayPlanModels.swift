import Foundation

/// What kind of day it is. The morning (6:00–8:30) is the same every day; the rest of the day
/// follows the periods of its kind.
enum DayKind: String, Codable, CaseIterable, Identifiable {
    case work, university, study, off
    var id: String { rawValue }
    var label: String {
        switch self {
        case .work: return "شغل"
        case .university: return "جامعة"
        case .study: return "دراسة"
        case .off: return "إجازة"
        }
    }
    var icon: String {
        switch self {
        case .work: return "briefcase.fill"
        case .university: return "graduationcap.fill"
        case .study: return "books.vertical.fill"
        case .off: return "sun.max.fill"
        }
    }
}

/// One step of the morning routine. Steps follow each other, so changing one duration moves
/// the ones after it. Optional steps (like a shower) are added on the days you want them.
struct MorningStep: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var minutes: Int
    var details = ""
    var optional = false
    /// "fitness" shows the day's morning workout, "breakfast" the planned breakfast.
    var source = ""

    init(title: String, minutes: Int, details: String = "", optional: Bool = false, source: String = "") {
        self.title = title
        self.minutes = minutes
        self.details = details
        self.optional = optional
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? 30
        details = try c.decodeIfPresent(String.self, forKey: .details) ?? ""
        optional = try c.decodeIfPresent(Bool.self, forKey: .optional) ?? false
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
    }
}

/// A block of the day after the morning ("شغل ١ · 8:30–12:30"). What you do in it comes from
/// the weekly plan, and can be changed for one day.
struct DayPeriod: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var start: Int          // minutes after midnight
    var end: Int
    var icon = "circle"
    /// Empty plan = the evening workout from the fitness week.
    var fromFitness = false

    init(title: String, start: Int, end: Int, icon: String = "circle", fromFitness: Bool = false) {
        self.title = title
        self.start = start
        self.end = end
        self.icon = icon
        self.fromFitness = fromFitness
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        start = try c.decodeIfPresent(Int.self, forKey: .start) ?? 510
        end = try c.decodeIfPresent(Int.self, forKey: .end) ?? 600
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "circle"
        fromFitness = try c.decodeIfPresent(Bool.self, forKey: .fromFitness) ?? false
    }

    var timeText: String { "\(clock(start))–\(clock(end))" }
}

func clock(_ minute: Int) -> String { String(format: "%d:%02d", (minute / 60) % 24, minute % 60) }

/// How far a project (a quarter goal) has come, measured by you every few days.
struct ProjectCheckIn: Codable, Identifiable, Equatable {
    var id = UUID()
    var goal: UUID
    var day: String
    var percent: Int
    var note = ""
    var withFriend = false

    init(goal: UUID, day: String, percent: Int, note: String = "", withFriend: Bool = false) {
        self.goal = goal
        self.day = day
        self.percent = percent
        self.note = note
        self.withFriend = withFriend
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        goal = try c.decode(UUID.self, forKey: .goal)
        day = try c.decodeIfPresent(String.self, forKey: .day) ?? ""
        percent = try c.decodeIfPresent(Int.self, forKey: .percent) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        withFriend = try c.decodeIfPresent(Bool.self, forKey: .withFriend) ?? false
    }
}

/// Everything about how days are organised. All of it can be changed inside the app.
struct PlannerSettings: Codable, Equatable {
    var morningStart = 360
    var morning: [MorningStep] = PlannerSettings.defaultMorning
    /// DayKind.rawValue -> the periods after the morning.
    var periods: [String: [DayPeriod]] = PlannerSettings.defaultPeriods
    /// Weekdays that may be university days (2 = Monday, 4 = Wednesday): the app asks.
    var uniDays: [Int] = [2, 4]
    /// Exam season: every day follows the study periods (the morning stays the same).
    var studyMode = false
    var holidays: [String] = []
    /// "weekday|periodID" -> what to do in that period on that weekday.
    var weekPlan: [String: String] = [:]
    var checkIns: [ProjectCheckIn] = []
    var morningReminder = true
    var morningReminderMinute = 370       // 6:10: write the 3 priorities and the rough plan
    var periodReminders = true
    var nightReminder = true
    var nightMinute = 21 * 60 + 30        // 21:30: what got done, move the rest to tomorrow
    var reviewReminder = true
    var reviewMinute = 20 * 60 + 30       // Friday 20:30
    /// The daily social media steps (no times): idea, edit, shoot.
    var social: [SocialStep] = PlannerSettings.defaultSocial
    /// Gym days (1 = Sunday … 7 = Saturday): Saturday, Sunday, Monday, Wednesday, Thursday.
    var gymDays: [Int] = [7, 1, 2, 4, 5]
    /// Meals from outside allowed per week before it counts as a slip.
    var outsideMealsPerWeek = 1
    /// Colour of the pinned quarter-projects box (index into Theme.projectColors).
    var projectsColor = 0
    /// 5 once the fitness week follows the gym days above.
    var fitnessVersion = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PlannerSettings()
        morningStart = try c.decodeIfPresent(Int.self, forKey: .morningStart) ?? d.morningStart
        morning = try c.decodeIfPresent([MorningStep].self, forKey: .morning) ?? d.morning
        periods = try c.decodeIfPresent([String: [DayPeriod]].self, forKey: .periods) ?? d.periods
        uniDays = try c.decodeIfPresent([Int].self, forKey: .uniDays) ?? d.uniDays
        studyMode = try c.decodeIfPresent(Bool.self, forKey: .studyMode) ?? false
        holidays = try c.decodeIfPresent([String].self, forKey: .holidays) ?? []
        weekPlan = try c.decodeIfPresent([String: String].self, forKey: .weekPlan) ?? [:]
        checkIns = try c.decodeIfPresent([ProjectCheckIn].self, forKey: .checkIns) ?? []
        morningReminder = try c.decodeIfPresent(Bool.self, forKey: .morningReminder) ?? true
        morningReminderMinute = try c.decodeIfPresent(Int.self, forKey: .morningReminderMinute) ?? d.morningReminderMinute
        periodReminders = try c.decodeIfPresent(Bool.self, forKey: .periodReminders) ?? true
        nightReminder = try c.decodeIfPresent(Bool.self, forKey: .nightReminder) ?? true
        nightMinute = try c.decodeIfPresent(Int.self, forKey: .nightMinute) ?? d.nightMinute
        reviewReminder = try c.decodeIfPresent(Bool.self, forKey: .reviewReminder) ?? true
        reviewMinute = try c.decodeIfPresent(Int.self, forKey: .reviewMinute) ?? d.reviewMinute
        social = try c.decodeIfPresent([SocialStep].self, forKey: .social) ?? d.social
        gymDays = try c.decodeIfPresent([Int].self, forKey: .gymDays) ?? d.gymDays
        outsideMealsPerWeek = try c.decodeIfPresent(Int.self, forKey: .outsideMealsPerWeek) ?? 1
        projectsColor = try c.decodeIfPresent(Int.self, forKey: .projectsColor) ?? 0
        fitnessVersion = try c.decodeIfPresent(Int.self, forKey: .fitnessVersion) ?? 0
    }

    static let defaultSocial: [SocialStep] = [
        SocialStep(title: "لقيت فكرة للفيديو اليوم"),
        SocialStep(title: "مونتاج فيديو امبارح"),
        SocialStep(title: "تصوير فيديو اليوم"),
    ]

    static let defaultMorning: [MorningStep] = [
        MorningStep(title: "الاستيقاظ وترتيب السرير", minutes: 30, details: "اكتب أهم ٣ لليوم وخطة سريعة"),
        MorningStep(title: "الوضوء وصلاة الفجر", minutes: 30),
        MorningStep(title: "قرآن، إسبانية، حركة", minutes: 30, source: "fitness"),
        MorningStep(title: "استحمام", minutes: 15, optional: true),
        MorningStep(title: "العناية الشخصية والتجهيز", minutes: 30),
        MorningStep(title: "الفطور ومراجعة خطة اليوم", minutes: 30, source: "breakfast"),
    ]

    static let defaultPeriods: [String: [DayPeriod]] = [
        DayKind.work.rawValue: [
            DayPeriod(title: "شغل ١", start: 510, end: 750, icon: "briefcase.fill"),
            DayPeriod(title: "غدا وراحة", start: 750, end: 810, icon: "fork.knife"),
            DayPeriod(title: "شغل ٢", start: 810, end: 1020, icon: "laptopcomputer"),
            DayPeriod(title: "رياضة المسا", start: 1050, end: 1140, icon: "dumbbell.fill", fromFitness: true),
            DayPeriod(title: "المسا", start: 1140, end: 1320, icon: "moon.stars.fill"),
        ],
        DayKind.university.rawValue: [
            DayPeriod(title: "الجامعة", start: 510, end: 840, icon: "graduationcap.fill"),
            DayPeriod(title: "غدا وراحة", start: 840, end: 900, icon: "fork.knife"),
            DayPeriod(title: "شغل", start: 900, end: 1050, icon: "briefcase.fill"),
            DayPeriod(title: "رياضة المسا", start: 1050, end: 1140, icon: "dumbbell.fill", fromFitness: true),
            DayPeriod(title: "المسا", start: 1140, end: 1320, icon: "moon.stars.fill"),
        ],
        DayKind.study.rawValue: [
            DayPeriod(title: "دراسة ١", start: 510, end: 690, icon: "books.vertical.fill"),
            DayPeriod(title: "دراسة ٢", start: 720, end: 870, icon: "book.fill"),
            DayPeriod(title: "غدا وراحة", start: 870, end: 930, icon: "fork.knife"),
            DayPeriod(title: "مراجعة وحل أسئلة", start: 930, end: 1080, icon: "pencil.and.list.clipboard"),
            DayPeriod(title: "رياضة خفيفة", start: 1080, end: 1140, icon: "figure.walk", fromFitness: true),
            DayPeriod(title: "المسا", start: 1140, end: 1320, icon: "moon.stars.fill"),
        ],
        DayKind.off.rawValue: [
            DayPeriod(title: "صباح حر", start: 510, end: 780, icon: "sun.max.fill"),
            DayPeriod(title: "عيلة وأصحاب", start: 780, end: 1080, icon: "person.2.fill"),
            DayPeriod(title: "المسا", start: 1080, end: 1320, icon: "moon.stars.fill"),
        ],
    ]
}

/// Short Arabic duration: 45 د · ١ س · ١ س ٣٠ د
func durationText(_ minutes: Int) -> String {
    let h = minutes / 60, m = minutes % 60
    if h == 0 { return "\(m) د" }
    return m == 0 ? "\(h) س" : "\(h) س \(m) د"
}

/// One daily social media step.
struct SocialStep: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String

    init(title: String) { self.title = title }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
    }
}
