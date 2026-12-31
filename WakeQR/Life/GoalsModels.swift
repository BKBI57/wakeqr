import SwiftUI

// The goals planner: vision → a goal per life area for the year → 3 goals per quarter →
// 3 goals, habits and a book per month → 3 priorities per day → a review every Saturday.
// Everything is saved inside life.json (LifeData.goals) and every field decodes with a default.

enum LifeArea: String, Codable, CaseIterable, Identifiable {
    case health, family, work, money, learning, fun
    var id: String { rawValue }
    var label: String {
        switch self {
        case .health: "الصحة والطاقة"
        case .family: "العائلة والأصدقاء"
        case .work: "العمل والمشاريع"
        case .money: "المال"
        case .learning: "التعلّم والنمو"
        case .fun: "الراحة والمتعة"
        }
    }
    var icon: String {
        switch self {
        case .health: "heart.fill"
        case .family: "person.2.fill"
        case .work: "briefcase.fill"
        case .money: "banknote.fill"
        case .learning: "book.fill"
        case .fun: "sparkles"
        }
    }
    var color: Color {
        switch self {
        case .health: Color(hex: 0xE88C8C)
        case .family: Color(hex: 0xE39AB5)
        case .work: Color(hex: 0x94A3F5)
        case .money: Color(hex: 0x8CCB9B)
        case .learning: Color(hex: 0x7FB8E6)
        case .fun: Color(hex: 0xE8C468)
        }
    }
}

struct GoalStep: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done = false
    var due: String?            // yyyy-MM-dd, optional "before" date

    init(title: String, done: Bool = false, due: String? = nil) {
        self.title = title; self.done = done; self.due = due
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        due = try c.decodeIfPresent(String.self, forKey: .due)
    }
}

/// `period` says where the goal lives: "2027" (year), "2027-Q1" (quarter) or "2027-01" (month).
struct Goal: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var area: LifeArea = .health
    var period: String
    var steps: [GoalStep] = []
    var deadline: String?
    var note = ""

    init(title: String, area: LifeArea = .health, period: String, steps: [GoalStep] = [], deadline: String? = nil, note: String = "") {
        self.title = title; self.area = area; self.period = period
        self.steps = steps; self.deadline = deadline; self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        area = (try? c.decodeIfPresent(LifeArea.self, forKey: .area)) ?? .health
        period = try c.decodeIfPresent(String.self, forKey: .period) ?? ""
        steps = try c.decodeIfPresent([GoalStep].self, forKey: .steps) ?? []
        deadline = try c.decodeIfPresent(String.self, forKey: .deadline)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }

    var progress: Double {
        steps.isEmpty ? 0 : Double(steps.filter(\.done).count) / Double(steps.count)
    }
}

struct MonthBook: Codable, Equatable {
    var title = ""
    var author = ""
    var rating = 0                     // 0…5
    var quote = ""
    var pages: [String: Int] = [:]     // day → pages read

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        rating = try c.decodeIfPresent(Int.self, forKey: .rating) ?? 0
        quote = try c.decodeIfPresent(String.self, forKey: .quote) ?? ""
        pages = try c.decodeIfPresent([String: Int].self, forKey: .pages) ?? [:]
    }

    var totalPages: Int { pages.values.reduce(0, +) }
}

/// One month: its focus line, up to 7 habits with a tick per day, and the book.
struct MonthPlan: Codable, Equatable {
    var focus = ""
    var habits: [String] = []
    var ticks: [String: [Int]] = [:]   // day → indices of habits done
    var book = MonthBook()
    var reward = ""                    // the month's reward for keeping going

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        focus = try c.decodeIfPresent(String.self, forKey: .focus) ?? ""
        habits = try c.decodeIfPresent([String].self, forKey: .habits) ?? []
        ticks = try c.decodeIfPresent([String: [Int]].self, forKey: .ticks) ?? [:]
        book = try c.decodeIfPresent(MonthBook.self, forKey: .book) ?? MonthBook()
        reward = try c.decodeIfPresent(String.self, forKey: .reward) ?? ""
    }
}

/// Saturday's review of the week that ends that day.
struct WeeklyReview: Codable, Equatable {
    var score = 0                      // 1…10, 0 = not rated
    var wins = ""
    var missed = ""
    var why = ""
    var change = ""
    var nextFocus = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        score = try c.decodeIfPresent(Int.self, forKey: .score) ?? 0
        wins = try c.decodeIfPresent(String.self, forKey: .wins) ?? ""
        missed = try c.decodeIfPresent(String.self, forKey: .missed) ?? ""
        why = try c.decodeIfPresent(String.self, forKey: .why) ?? ""
        change = try c.decodeIfPresent(String.self, forKey: .change) ?? ""
        nextFocus = try c.decodeIfPresent(String.self, forKey: .nextFocus) ?? ""
    }

    var isEmpty: Bool { score == 0 && wins.isEmpty && missed.isEmpty && change.isEmpty && nextFocus.isEmpty }
}

struct GoalsData: Codable, Equatable {
    var vision = ""                    // life in three years, written as if it already happened
    var word = ""                      // one word for the year
    var promise = ""                   // a promise to yourself
    var bestSelf = ""                  // three words for the best version of you
    var goals: [Goal] = []
    var months: [String: MonthPlan] = [:]        // "2027-01" → plan
    var reviews: [String: WeeklyReview] = [:]    // Saturday's day key → review
    var reminderOn = true
    var reminderMinute = 6 * 60 + 30             // daily focus reminder time

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vision = try c.decodeIfPresent(String.self, forKey: .vision) ?? ""
        word = try c.decodeIfPresent(String.self, forKey: .word) ?? ""
        promise = try c.decodeIfPresent(String.self, forKey: .promise) ?? ""
        bestSelf = try c.decodeIfPresent(String.self, forKey: .bestSelf) ?? ""
        goals = try c.decodeIfPresent([Goal].self, forKey: .goals) ?? []
        months = try c.decodeIfPresent([String: MonthPlan].self, forKey: .months) ?? [:]
        reviews = try c.decodeIfPresent([String: WeeklyReview].self, forKey: .reviews) ?? [:]
        reminderOn = try c.decodeIfPresent(Bool.self, forKey: .reminderOn) ?? true
        reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? 6 * 60 + 30
    }
}

/// Period keys and labels.
enum Period {
    static func year(_ d: Date) -> String { String(Calendar.current.component(.year, from: d)) }
    static func quarterNumber(_ d: Date) -> Int { (Calendar.current.component(.month, from: d) - 1) / 3 + 1 }
    static func quarter(_ d: Date) -> String { "\(year(d))-Q\(quarterNumber(d))" }
    static func month(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: d)
        return String(format: "%04d-%02d", c.year ?? 2027, c.month ?? 1)
    }
    static let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
                             "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
    static let quarterNames = ["الربع الأول", "الربع الثاني", "الربع الثالث", "الربع الرابع"]
    static func monthName(_ d: Date) -> String { monthNames[Calendar.current.component(.month, from: d) - 1] }
    /// "يناير – مارس" for the quarter that contains `d`.
    static func quarterRange(_ d: Date) -> String {
        let q = quarterNumber(d)
        return "\(monthNames[(q - 1) * 3]) – \(monthNames[(q - 1) * 3 + 2])"
    }
}

/// Short lines for the daily reminder. They rotate so the reminder never reads the same twice
/// in a row — a line seen every day stops being read.
enum FocusQuotes {
    static let lines = [
        "ابدأ بخطوات صغيرة، ابدأ اليوم، واستمر.",
        "الهدف بدون خطة مجرد أمنية.",
        "مش مطلوب تكون مثالي، مطلوب تكون مستمر.",
        "النظام اللي بتمشي عليه أهم من النتيجة اللي بتحلم فيها.",
        "اللي بتعمله كل يوم أهم من اللي بتعمله مرة وحدة.",
        "قسّم الهدف الكبير لخطوة بتبدأ فيها اليوم.",
        "التعب مؤقت، والندم بيطوّل.",
        "ركّز على ٣ أشياء بس اليوم، والباقي بيستنى.",
        "كل يوم بتلتزم فيه، بتصوّت للشخص اللي بدك تصيره.",
        "الوضوح قبل السرعة: شو أهم شي اليوم؟",
        "ما تستنى الحماس، الالتزام بيجيب الحماس.",
        "يوم واحد منيح أحسن من أسبوع خطط.",
        "إذا ما بتقيسه، ما بتقدر تحسّنه.",
        "ابدأ والغاية في ذهنك.",
        "الإنجاز الكبير هو مجموع أيام عادية التزمت فيها.",
        "خلّي هدفك قدام عينك، مش بس على الورق.",
        "شو الخطوة الوحدة اللي لو عملتها اليوم بتقرّبك؟",
        "الراحة جزء من الخطة، مش هروب منها.",
        "صحتك هي الأساس اللي بتبني عليه كل شي.",
        "ارجع للمسار بسرعة، يوم ضايع ما بيلغي الطريق.",
    ]
    static func line(for date: Date, offset: Int = 0) -> String {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return lines[(day + offset) % lines.count]
    }
}
