import Foundation

/// First-launch content. Every value here is a starting point the user edits;
/// no nutrition numbers are invented except creatine (it has none).
extension LifeStore {

    static func starterData() -> LifeData {
        var d = LifeData()

        // Starter workouts (no weights: the user fills in what they actually lift).
        let push = Workout(name: "دفع: صدر وكتف وترايسبس", exercises: [
            Exercise(name: "بنش برس", sets: 3, reps: 10, restSeconds: 120),
            Exercise(name: "بنش مائل دمبل", sets: 3, reps: 10, restSeconds: 90),
            Exercise(name: "ضغط كتف دمبل", sets: 3, reps: 10, restSeconds: 90),
            Exercise(name: "رفرفة جانبية", sets: 3, reps: 12, restSeconds: 60),
            Exercise(name: "ترايسبس كيبل", sets: 3, reps: 12, restSeconds: 60),
        ])
        let pull = Workout(name: "سحب: ظهر وبايسبس", exercises: [
            Exercise(name: "سحب أمامي", sets: 3, reps: 10, restSeconds: 90),
            Exercise(name: "تجديف بالبار", sets: 3, reps: 10, restSeconds: 120),
            Exercise(name: "تجديف كيبل جالس", sets: 3, reps: 12, restSeconds: 90),
            Exercise(name: "فيس بول", sets: 3, reps: 15, restSeconds: 60),
            Exercise(name: "بايسبس دمبل", sets: 3, reps: 12, restSeconds: 60),
        ])
        let legs = Workout(name: "أرجل وكور", exercises: [
            Exercise(name: "سكوات", sets: 3, reps: 8, restSeconds: 150, icon: "figure.strengthtraining.functional"),
            Exercise(name: "رومانيان ديدلفت", sets: 3, reps: 10, restSeconds: 120, icon: "figure.strengthtraining.functional"),
            Exercise(name: "ليج برس", sets: 3, reps: 12, restSeconds: 90, icon: "figure.strengthtraining.functional"),
            Exercise(name: "سمانة واقف", sets: 3, reps: 15, restSeconds: 60, icon: "figure.strengthtraining.functional"),
            Exercise(name: "بلانك", sets: 3, reps: 1, restSeconds: 60, notes: "التكرار = ٤٥ ثانية", icon: "figure.core.training"),
        ])
        d.workouts = [push, pull, legs]

        // Week: index 0 = Sunday.
        let morning = [
            "كور + تمارين تنفّس (١٥ د)",
            "تحمّل: جري خفيف أو نط حبل (٢٠ د)",
            "مرونة وإطالة (١٥ د)",
            "كور + تمارين تنفّس (١٥ د)",
            "تحمّل: مشي سريع (٢٥ د)",
            "راحة — مشي خفيف",
            "مرونة واستشفاء (١٥ د)",
        ]
        let gym: [UUID?] = [push.id, nil, pull.id, nil, legs.id, nil, nil]
        for i in 0..<7 {
            d.week[i].morningWorkout = morning[i]
            d.week[i].gymWorkoutID = gym[i]
            d.week[i].recovery = gym[i] == nil ? "إطالة ١٠ د + نوم بدري" : "شاور بعد الجيم + إطالة"
            d.week[i].evening = gym[i] == nil ? "راحة — مشي خفيف ٢٠ د" : ""
        }

        // The routine starts empty: hours from 6:00 are there to fill in.
        d.routine = []
        d.routineVersion = 4
        applyGymDays(&d)

        d.liked = ["خبز عادي", "رز", "دجاج", "بطاطا", "فشار", "فواكه", "مكسرات", "تمر", "ساندويش", "شيك بروتين شوكولاتة", "حليب كامل الدسم"]
        d.disliked = ["موز", "لبن يوناني", "فليفلة حلوة", "بروكلي", "فاصوليا خضرا", "توست", "بيض مسلوق"]

        // Supplements: whey values are left at 0 on purpose — copy them from the tub's label.
        d.foodLibrary = [
            FoodItem(name: "Critical Whey شوكولاتة (سكوب)", grams: 30),
            FoodItem(name: "كرياتين Fit Fusion", grams: 5),
        ]
        applyStarterMealPlan(&d)
        return d
    }

    /// Seven blocks instead of twelve: small things are folded into the block they belong to.
    static func shortRoutine() -> [Activity] {
        func at(_ h: Int, _ m: Int) -> Int { h * 60 + m }
        return [
            Activity(title: "الصحيان والفجر", minute: at(4, 45), duration: 25, details: "امسح رمز QR، اطلع من الغرفة، وصلّي الفجر", icon: "alarm.fill", kind: .wake),
            Activity(title: "الوزن وتمرين الصبح", minute: at(5, 10), duration: 45, details: "الوزن بعد الحمام، بعدها تمرين اليوم وشاور", icon: "figure.run", kind: .morningWorkout),
            Activity(title: "قرآن وإسباني", minute: at(6, 0), duration: 50, details: "قرآن ٢٠ د، الضحى، وإسباني ٢٠ د", icon: "book.closed.fill"),
            Activity(title: "الفطور", minute: at(7, 0), duration: 20, icon: "fork.knife", kind: .meal),
            Activity(title: "الشغل", minute: at(8, 0), duration: 240, details: "ابدأ بأول أولوية من أولويات اليوم", icon: "briefcase.fill"),
            Activity(title: "الجيم", minute: at(18, 0), duration: 75, details: "حسب جدول الأسبوع", icon: "dumbbell.fill", kind: .gym),
            Activity(title: "عهد وتخطيط بكرا", minute: at(21, 0), duration: 15, details: "جاوب على عهد، واكتب أولويات بكرا الثلاث", icon: "checkmark.seal.fill"),
        ]
    }

    /// Titles of the long 2.x starter routine; a routine made only of these was never edited.
    static let oldStarterTitles: Set<String> = [
        "الصحيان (WakeQR)", "صلاة الفجر", "الحمام والوزن", "تمرين الصبح", "استشفاء وشاور", "قراءة قرآن",
        "صلاة الضحى", "تعلّم الإسباني", "الفطور", "تخطيط الشغل وتنفيذه", "الجيم", "عشا خفيف وتحضير النوم",
    ]

    /// 4.0: the routine starts empty. A starter routine (long or short) that was never edited is
    /// cleared once; anything the user added or renamed is kept.
    static func applyEmptyRoutine(_ d: inout LifeData) {
        guard d.routineVersion < 4 else { return }
        let starter = oldStarterTitles.union(shortRoutine().map(\.title))
        if d.routine.allSatisfy({ starter.contains($0.title) }) { d.routine = [] }
        d.routineVersion = 4
    }

    static let whey = "Critical Whey شوكولاتة (سكوب)"

    /// A starting week of meals built from the liked foods (lunch biggest, dinner light).
    /// Names and grams only: the values stay 0 until the user copies them from the label.
    static func applyStarterMealPlan(_ d: inout LifeData) {
        d.mealPlanSeeded = true
        let names = ["خبز عادي", "حليب كامل الدسم", "تمر", "مكسرات", "فواكه", "رز", "صدر دجاج", "بطاطا", "ساندويش دجاج", "فشار"]
        for n in names where !d.foodLibrary.contains(where: { $0.name == n }) {
            d.foodLibrary.append(FoodItem(name: n, grams: 100))
        }
        if !d.foodLibrary.contains(where: { $0.name == whey }) { d.foodLibrary.append(FoodItem(name: whey, grams: 30)) }

        func p(_ n: String, _ g: Double) -> PlannedFood { PlannedFood(name: n, grams: g) }
        for i in 0..<7 where d.week[i].meals.isEmpty {
            d.week[i].meals = [
                MealSlot.breakfast.rawValue: [p("خبز عادي", 100), p("حليب كامل الدسم", 250), p("تمر", 30)],
                MealSlot.snack1.rawValue: [p("مكسرات", 30), p("فواكه", 150)],
                MealSlot.lunch.rawValue: i % 2 == 0
                    ? [p("رز", 250), p("صدر دجاج", 200)]
                    : [p("بطاطا", 300), p("صدر دجاج", 200)],
                MealSlot.snack2.rawValue: [p(whey, 30), p("حليب كامل الدسم", 250)],
                MealSlot.dinner.rawValue: i == 5
                    ? [p("ساندويش دجاج", 200), p("فشار", 40)]
                    : [p("ساندويش دجاج", 200)],
            ]
        }
    }
}


/// Sample history used only when the app is launched with `-seedDemo YES`
/// (the CI screenshot run). A normal launch never calls this.
extension LifeStore {
    static func demoData(today: Date = Date()) -> LifeData {
        var d = starterData()
        let cal = Calendar.current
        let start = cal.startOfDay(for: today)
        func day(_ back: Int) -> Date { cal.date(byAdding: .day, value: -back, to: start) ?? start }

        for back in stride(from: 34, through: 0, by: -1) {
            let w = 72.4 - Double(34 - back) * 0.035 + [0.3, -0.2, 0.1, -0.3, 0.2, 0, -0.1][back % 7]
            var e = BodyEntry(day: key(day(back)), weight: (w * 10).rounded() / 10)
            if back % 7 == 0 { e.waist = 84 - Double(34 - back) * 0.04 }
            if back > 0 { e.steps = 6500 + (back * 917) % 6000 }
            d.body.append(e)
        }

        // Sample label values (CI screenshots only).
        let sample: [String: (Double, Double, Double, Double)] = [
            "رز": (130, 2.7, 28, 0.3), "صدر دجاج": (165, 31, 0, 3.6), "خبز عادي": (275, 9, 55, 1.2),
            "حليب كامل الدسم": (61, 3.2, 4.8, 3.3), "تمر": (282, 2.5, 75, 0.4), "بطاطا": (87, 1.9, 20, 0.1),
        ]
        for i in d.foodLibrary.indices {
            if let v = sample[d.foodLibrary[i].name] {
                d.foodLibrary[i].kcal100 = v.0; d.foodLibrary[i].protein100 = v.1
                d.foodLibrary[i].carbs100 = v.2; d.foodLibrary[i].fat100 = v.3
            }
        }
        let lib = Dictionary(uniqueKeysWithValues: d.foodLibrary.map { ($0.name, $0) })
        func f(_ n: String) -> FoodItem { (lib[n] ?? FoodItem(name: n)).copy() }
        for back in 0...13 {
            var rec = DayRecord()
            rec.meals["breakfast"] = [f("خبز عادي"), f("حليب كامل الدسم"), f("تمر")]
            rec.meals["lunch"] = [f("رز"), f("صدر دجاج")]
            if back > 0 {
                rec.meals["dinner"] = [f("خبز عادي"), f("صدر دجاج")]
                rec.water = 6 + back % 3
                rec.done = d.routine.filter { _ in Bool.random() || back % 2 == 0 }.map(\.id)
            } else {
                rec.water = 4
                rec.done = Array(d.routine.prefix(5).map(\.id))
            }
            d.days[key(day(back))] = rec
        }

        if let bench = d.workouts.first?.exercises.first {
            for (i, back) in [21, 14, 7].enumerated() {
                let w = 40 + Double(i) * 2.5
                d.exerciseLogs.append(ExerciseLog(day: key(day(back)), exerciseID: bench.id,
                                                  sets: [SetLog(weight: w, reps: 10), SetLog(weight: w, reps: 10), SetLog(weight: w, reps: i == 2 ? 10 : 8)]))
            }
        }

        // Goals planner sample (CI screenshots only).
        let pt = Planner.today
        let year = Period.year(pt), q = Period.quarter(pt), m = Period.month(pt)
        d.goals.owner = "بركات"
        d.goals.bestSelf = "منضبط، هادي، قوي"
        d.goals.vision = "صحتي ممتازة ووزني ٧٨ كغ عضل، شغلي ماشي ومستقر، وبحكي إسباني."
        d.goals.word = "الانضباط"
        d.goals.promise = "ما أرجع للسرير بعد الفجر."
        d.goals.goals = [
            Goal(title: "أوصل ٧٨ كغ بجسم رياضي", area: .health, period: year),
            Goal(title: "دخل ثابت من مشروعي", area: .work, period: year),
            Goal(title: "أحكي إسباني بطلاقة", area: .learning, period: year),
            Goal(title: "أزيد وزني ٣ كغ", area: .health, period: q, steps: [
                GoalStep(title: "٢٦٠٠ سعرة كل يوم", done: true),
                GoalStep(title: "جيم ٣ مرات بالأسبوع", done: true),
                GoalStep(title: "وزن كل صبح"),
            ]),
            Goal(title: "أول ٥ عملاء", area: .work, period: q, steps: [
                GoalStep(title: "بورتفوليو جاهز", done: true),
                GoalStep(title: "١٠ رسائل بالأسبوع"),
            ]),
            Goal(title: "أخلص مستوى A2 إسباني", area: .learning, period: q),
        ]
        var mp = MonthPlan()
        mp.focus = "الالتزام بالأكل والجيم"
        mp.habits = ["صحيان ٤:٤٥", "٢٦٠٠ سعرة", "قراءة", "إسباني"]
        mp.ticks[key(pt)] = [0, 2]
        mp.book.pages[key(pt)] = 12
        mp.dates = "١٥ — موعد تسليم المشروع\n٢٢ — عيد ميلاد أمي"
        mp.book.title = "العادات السبع للناس الأكثر فعالية"
        mp.book.author = "ستيفن كوفي"
        d.goals.months[m] = mp
        var todayRec = d.days[key(pt)] ?? DayRecord()
        todayRec.top3 = ["تسليم تصميم العميل", "موقع BKBI: صفحة الأسعار", "٢٠ دقيقة إسباني"]
        todayRec.top3Done = [true, false, true]
        todayRec.top3Start = [9 * 60, 13 * 60, 21 * 60]
        todayRec.top3End = [11 * 60, 15 * 60, 21 * 60 + 20]
        todayRec.top3Notes = ["ابعتله النسخة الثانية", "", ""]
        todayRec.socialDone = Array(d.planner.social.prefix(2).map(\.id))
        todayRec.gymDone = false
        todayRec.plan = "الصبح تصميم العميل، بعد الغدا موقع BKBI، وبالليل جيم وإسباني."
        todayRec.morningDone = true
        todayRec.note = "اتصل بالعميل قبل الساعة ١٢"
        d.days[key(pt)] = todayRec
        var late = TaskItem(title: "رد على إيميلات الأسبوع", day: key(pt), priority: .medium, minutes: 30)
        late.postponed = 1
        d.tasks += [
            TaskItem(title: "شراء أكل الأسبوع", day: key(pt), priority: .low, done: true, minutes: 45),
            late,
            TaskItem(title: "اتصال مع المحاسب", day: key(pt), priority: .medium, minutes: 15),
        ]
        // Earlier days of this week and last week, so the week page has something to show.
        for back in 1...9 {
            guard let x = cal.date(byAdding: .day, value: -back, to: pt) else { continue }
            var r = d.days[key(x)] ?? DayRecord()
            r.morningDone = back % 4 != 0
            r.top3 = ["مهمة الشغل الأهم", "خطوة بمشروع", back % 2 == 0 ? "قراءة ٢٠ صفحة" : ""]
            r.top3Done = [true, back % 3 != 0, back % 2 == 0]
            r.socialDone = Array(d.planner.social.prefix(back % 3 == 0 ? 2 : 3).map(\.id))
            r.gymDone = d.planner.gymDays.contains(weekday(x)) && back % 5 != 0
            r.ateOut = back == 2 || back == 6
            d.days[key(x)] = r
        }
        if let g = d.goals.goals.first(where: { $0.period == q }) {
            let threeAgo = cal.date(byAdding: .day, value: -3, to: pt) ?? pt
            d.planner.checkIns = [
                ProjectCheckIn(goal: g.id, day: key(cal.date(byAdding: .day, value: -8, to: pt) ?? pt), percent: 30),
                ProjectCheckIn(goal: g.id, day: key(threeAgo), percent: 45, note: "خلصت الخطة", withFriend: true),
            ]
        }
        return d
    }
}

