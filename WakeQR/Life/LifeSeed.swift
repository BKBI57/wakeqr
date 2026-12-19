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
        }

        func at(_ h: Int, _ m: Int) -> Int { h * 60 + m }
        d.routine = [
            Activity(title: "الصحيان (WakeQR)", minute: at(4, 45), duration: 5, details: "امسح رمز QR وقوم من الغرفة", icon: "alarm.fill", kind: .wake),
            Activity(title: "صلاة الفجر", minute: at(4, 50), duration: 15, icon: "moon.haze.fill"),
            Activity(title: "الحمام والوزن", minute: at(5, 10), duration: 10, details: "الوزن بعد الحمام وقبل الفطور", icon: "scalemass.fill", kind: .weigh),
            Activity(title: "تمرين الصبح", minute: at(5, 20), duration: 20, details: "حسب جدول الأسبوع", icon: "figure.run", kind: .morningWorkout),
            Activity(title: "استشفاء وشاور", minute: at(5, 45), duration: 20, icon: "shower.fill"),
            Activity(title: "قراءة قرآن", minute: at(6, 10), duration: 20, icon: "book.closed.fill"),
            Activity(title: "صلاة الضحى", minute: at(6, 45), duration: 10, details: "بعد شروق الشمس بربع ساعة تقريبًا", icon: "sun.max.fill"),
            Activity(title: "تعلّم الإسباني", minute: at(7, 0), duration: 20, icon: "character.bubble.fill"),
            Activity(title: "الفطور", minute: at(7, 30), duration: 20, icon: "fork.knife", kind: .meal),
            Activity(title: "تخطيط الشغل وتنفيذه", minute: at(8, 0), duration: 240, details: "ابدأ بأهم مهمة", icon: "briefcase.fill"),
            Activity(title: "الجيم", minute: at(18, 0), duration: 75, details: "حسب جدول الأسبوع", icon: "dumbbell.fill", kind: .gym),
            Activity(title: "عشا خفيف وتحضير النوم", minute: at(21, 0), duration: 30, details: "جهّز خطة بكرا", icon: "bed.double.fill"),
        ]

        d.liked = ["خبز عادي", "رز", "دجاج", "بطاطا", "فشار", "فواكه", "مكسرات", "تمر", "ساندويش", "شيك بروتين شوكولاتة", "حليب كامل الدسم"]
        d.disliked = ["موز", "لبن يوناني", "فليفلة حلوة", "بروكلي", "فاصوليا خضرا", "توست", "بيض مسلوق"]

        // Supplements: whey values are left at 0 on purpose — copy them from the tub's label.
        d.foodLibrary = [
            FoodItem(name: "Critical Whey شوكولاتة (سكوب)", grams: 30),
            FoodItem(name: "كرياتين Fit Fusion", grams: 5),
        ]
        return d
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

        d.foodLibrary += [
            FoodItem(name: "رز أبيض مطبوخ", grams: 200, kcal100: 130, protein100: 2.7, carbs100: 28, fat100: 0.3),
            FoodItem(name: "صدر دجاج مشوي", grams: 180, kcal100: 165, protein100: 31, carbs100: 0, fat100: 3.6),
            FoodItem(name: "خبز عربي", grams: 90, kcal100: 275, protein100: 9, carbs100: 55, fat100: 1.2),
            FoodItem(name: "حليب كامل الدسم", grams: 300, kcal100: 61, protein100: 3.2, carbs100: 4.8, fat100: 3.3),
            FoodItem(name: "تمر", grams: 50, kcal100: 282, protein100: 2.5, carbs100: 75, fat100: 0.4),
        ]
        let lib = Dictionary(uniqueKeysWithValues: d.foodLibrary.map { ($0.name, $0) })
        func f(_ n: String) -> FoodItem { (lib[n] ?? FoodItem(name: n)).copy() }
        for back in 0...13 {
            var rec = DayRecord()
            rec.meals["breakfast"] = [f("خبز عربي"), f("حليب كامل الدسم"), f("تمر")]
            rec.meals["lunch"] = [f("رز أبيض مطبوخ"), f("صدر دجاج مشوي")]
            if back > 0 {
                rec.meals["dinner"] = [f("خبز عربي"), f("صدر دجاج مشوي")]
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
        d.tasks = [
            TaskItem(title: "تسليم تصميم العميل", day: key(start), priority: .high),
            TaskItem(title: "مراجعة درس الإسباني ٣", day: key(start), priority: .medium, done: true),
            TaskItem(title: "شراء أكل الأسبوع", day: key(start), priority: .low),
            TaskItem(title: "اجتماع الساعة ١١", day: key(cal.date(byAdding: .day, value: 1, to: start) ?? start), priority: .high),
        ]
        return d
    }
}

