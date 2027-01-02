import XCTest
@testable import WakeQR

@MainActor
final class LifeStoreTests: XCTestCase {

    private var url: URL!

    override func setUp() {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("life-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
    }

    private func date(_ s: String) -> Date { LifeStore.date(s) }

    func testFirstLaunchHasStarterValues() {
        let store = LifeStore(fileURL: url)
        XCTAssertEqual(store.data.targets.heightCm, 182)
        XCTAssertEqual(store.data.targets.calories, 2600)
        XCTAssertEqual(store.data.targets.protein, 130)
        XCTAssertEqual(store.currentWeight.value, 71)
        XCTAssertFalse(store.currentWeight.logged)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "starter data is written on first launch")
    }

    func testEverythingSurvivesARelaunch() {
        let a = LifeStore(fileURL: url)
        let today = Date()
        a.setBody(on: today, weight: 70.6)
        a.addTask("مهمة", priority: .high, on: today)
        a.addFood(FoodItem(name: "رز", grams: 200, kcal100: 130, protein100: 2.7, carbs100: 28, fat100: 0.3), to: .lunch, on: today)
        a.data.targets.calories = 2700
        let ex = a.data.workouts[0].exercises[0]
        a.saveLog(exerciseID: ex.id, on: today, sets: [SetLog(weight: 40, reps: 10)])

        let b = LifeStore(fileURL: url)
        XCTAssertEqual(b.data, a.data)
        XCTAssertEqual(b.currentWeight.value, 70.6)
        XCTAssertEqual(b.data.targets.calories, 2700)
        XCTAssertEqual(b.tasks(on: today).first?.title, "مهمة")
        XCTAssertEqual(b.log(for: ex.id, on: today)?.sets.first?.weight, 40)
    }

    func testOldFileWithMissingFieldsStillLoads() throws {
        try #"{"targets":{"heightCm":180,"referenceWeight":70,"calories":2500,"protein":120,"carbs":300,"fat":70,"steps":8000,"waterGlasses":8}}"#
            .data(using: .utf8)!.write(to: url)
        let store = LifeStore(fileURL: url)
        XCTAssertEqual(store.data.targets.calories, 2500)
        XCTAssertEqual(store.data.week.count, 7)
        XCTAssertTrue(store.data.routine.isEmpty)
    }

    func testGymBlockOnlyOnGymDays() {
        let store = LifeStore(fileURL: url)
        store.data.routine = [Activity(title: "الجيم", minute: 18 * 60, kind: .gym)]
        // Gym days: Sat, Sun, Mon, Wed, Thu. Tuesday is rest.
        let sunday = date("2026-12-20"), tuesday = date("2026-12-22")
        XCTAssertEqual(LifeStore.weekday(sunday), 1)
        XCTAssertTrue(store.timeline(for: sunday).contains { $0.kind == .gym })
        XCTAssertFalse(store.timeline(for: tuesday).contains { $0.kind == .gym })
    }

    func testDayChangesDoNotLeakIntoOtherDays() {
        let store = LifeStore(fileURL: url)
        store.data.routine = [Activity(title: "قرآن", minute: 6 * 60)]
        let sunday = date("2026-12-20"), nextSunday = date("2026-12-27")
        store.updateDay(sunday) { $0.morningWorkout = "سباحة" }
        XCTAssertEqual(store.morningWorkout(for: sunday), "سباحة")
        XCTAssertNotEqual(store.morningWorkout(for: nextSunday), "سباحة")

        let quran = store.data.routine.first { $0.title.contains("قرآن") }!
        store.removeActivity(quran, on: sunday)
        XCTAssertFalse(store.timeline(for: sunday).contains { $0.id == quran.id })
        XCTAssertTrue(store.timeline(for: nextSunday).contains { $0.id == quran.id })

        let extra = Activity(title: "دكتور", minute: 600)
        store.saveActivity(extra, on: sunday, oneOff: true)
        XCTAssertTrue(store.timeline(for: sunday).contains { $0.id == extra.id })
        XCTAssertFalse(store.timeline(for: nextSunday).contains { $0.id == extra.id })
        XCTAssertFalse(store.data.routine.contains { $0.id == extra.id })
    }

    func testTimelineIsChronological() {
        let store = LifeStore(fileURL: url)
        let mins = store.timeline(for: date("2026-12-20")).map(\.minute)
        XCTAssertEqual(mins, mins.sorted())
    }

    func testMacrosFollowGrams() {
        var rice = FoodItem(name: "رز", grams: 100, kcal100: 130, protein100: 2.7, carbs100: 28, fat100: 0.3)
        XCTAssertEqual(rice.kcal, 130, accuracy: 0.001)
        rice.grams = 250
        XCTAssertEqual(rice.kcal, 325, accuracy: 0.001)
        XCTAssertEqual(rice.carbs, 70, accuracy: 0.001)
        let m = Macros.of([rice, FoodItem(name: "دجاج", grams: 200, kcal100: 165, protein100: 31)])
        XCTAssertEqual(m.kcal, 655, accuracy: 0.001)
        XCTAssertEqual(m.protein, 6.75 + 62, accuracy: 0.001)
    }

    func testCopyPreviousMeal() {
        let store = LifeStore(fileURL: url)
        let d1 = date("2026-12-10"), d2 = date("2026-12-12")
        store.addFood(FoodItem(name: "تمر", grams: 50), to: .breakfast, on: d1)
        XCTAssertTrue(store.copyPreviousMeal(.breakfast, to: d2))
        XCTAssertEqual(store.meal(.breakfast, on: d2).map(\.name), ["تمر"])
        XCTAssertNotEqual(store.meal(.breakfast, on: d2)[0].id, store.meal(.breakfast, on: d1)[0].id)
        XCTAssertFalse(store.copyPreviousMeal(.dinner, to: d2))
    }

    func testOverloadSuggestionOnlyWhenEveryRepWasDone() {
        let ex = Exercise(name: "بنش", sets: 3, reps: 10, weight: 40)
        let full = ExerciseLog(day: "2026-12-01", exerciseID: ex.id, sets: Array(repeating: SetLog(weight: 40, reps: 10), count: 3))
        let short = ExerciseLog(day: "2026-12-01", exerciseID: ex.id,
                                sets: [SetLog(weight: 40, reps: 10), SetLog(weight: 40, reps: 10), SetLog(weight: 40, reps: 8)])
        XCTAssertNotNil(LifeStore.overloadSuggestion(exercise: ex, last: full))
        XCTAssertTrue(LifeStore.overloadSuggestion(exercise: ex, last: full)!.contains("42.5"))
        XCTAssertNil(LifeStore.overloadSuggestion(exercise: ex, last: short))
        XCTAssertNil(LifeStore.overloadSuggestion(exercise: ex, last: nil))
    }

    func testPreviousSessionComparison() {
        let store = LifeStore(fileURL: url)
        let ex = store.data.workouts[0].exercises[0]
        store.saveLog(exerciseID: ex.id, on: date("2026-12-01"), sets: [SetLog(weight: 40, reps: 10)])
        store.saveLog(exerciseID: ex.id, on: date("2026-12-08"), sets: [SetLog(weight: 42.5, reps: 10)])
        XCTAssertEqual(store.previousLog(for: ex.id, before: date("2026-12-08"))?.topWeight, 40)
        XCTAssertEqual(store.logs(for: ex.id).count, 2)
        // Re-saving the same day replaces, never duplicates.
        store.saveLog(exerciseID: ex.id, on: date("2026-12-08"), sets: [SetLog(weight: 45, reps: 8)])
        XCTAssertEqual(store.logs(for: ex.id).count, 2)
    }

    func testWeeklyAverageAndBodyCorrections() {
        let store = LifeStore(fileURL: url)
        store.setBody(on: date("2026-12-01"), weight: 72)
        store.setBody(on: date("2026-12-02"), weight: 71)
        store.setBody(on: date("2026-12-02"), waist: 84)
        XCTAssertEqual(store.bodyEntry(on: date("2026-12-02"))?.weight, 71, "adding waist keeps the weight")
        XCTAssertEqual(store.weeklyAverage(endingAt: date("2026-12-02"))!, 71.5, accuracy: 0.001)
        store.setBody(on: date("2026-12-02"), weight: .some(nil), waist: .some(nil))
        XCTAssertNil(store.bodyEntry(on: date("2026-12-02")))
    }

    func testOverdueTasksMoveForward() {
        let store = LifeStore(fileURL: url)
        store.addTask("قديمة", priority: .low, on: date("2026-12-01"))
        let today = date("2026-12-05")
        XCTAssertEqual(store.overdueTasks(before: today).count, 1)
        store.moveTask(store.overdueTasks(before: today)[0], to: today)
        XCTAssertEqual(store.tasks(on: today).count, 1)
        XCTAssertTrue(store.overdueTasks(before: today).isEmpty)
    }

    func testDislikedFoodWarning() {
        let store = LifeStore(fileURL: url)
        XCTAssertEqual(store.dislikedMatch("سلطة بروكلي"), "بروكلي")
        XCTAssertNil(store.dislikedMatch("رز ودجاج"))
    }

    func testWeeklyMealPlanUsesSavedValues() {
        let store = LifeStore(fileURL: url)
        let sunday = date("2026-12-20")
        let planned = store.plannedMeal(.lunch, on: sunday)
        XCTAssertFalse(planned.isEmpty, "starter plan has a lunch")
        XCTAssertEqual(planned.first?.kcal, 0, "no invented values")
        // Fill the label once; every planned day picks it up.
        let rice = planned[0]
        var lib = store.data.foodLibrary.first { $0.name == rice.name }!
        lib.kcal100 = 130
        store.saveToLibrary(lib)
        XCTAssertEqual(store.plannedMeal(.lunch, on: sunday)[0].kcal, 130 * rice.grams / 100, accuracy: 0.001)
        store.logPlannedMeal(.lunch, on: sunday)
        XCTAssertEqual(store.meal(.lunch, on: sunday).count, planned.count)
        XCTAssertTrue(store.meal(.lunch, on: date("2026-12-27")).isEmpty, "logging one day doesn't touch another")
    }

    func testOldFileGetsMealPlanOnce() throws {
        try #"{"week":[{},{},{},{},{},{},{}]}"#.data(using: .utf8)!.write(to: url)
        let a = LifeStore(fileURL: url)
        XCTAssertTrue(a.data.mealPlanSeeded)
        a.setPlannedFoods(.dinner, weekday: 1, [])
        let b = LifeStore(fileURL: url)
        XCTAssertTrue(b.plannedFoods(.dinner, weekday: 1).isEmpty, "user edits are not overwritten")
    }

    func testAlarmQRPayloadUnchanged() {
        XCTAssertEqual(AppModel.qrPayload, "WAKE_UP_BKBI")
    }

    func testNumberParsingAcceptsArabicDigits() {
        XCTAssertEqual(parseNumber("٧١٫٥"), 71.5)
        XCTAssertEqual(parseNumber("72,3"), 72.3)
        XCTAssertNil(parseNumber("abc"))
    }

    // MARK: 3.0 — short routine, goals planner, Ahd

    func testStarterRoutineIsEmpty() {
        let store = LifeStore(fileURL: url)
        XCTAssertTrue(store.data.routine.isEmpty)
        XCTAssertEqual(store.data.routineVersion, 4)
    }

    func testUneditedStarterRoutinesAreClearedButEditedOneIsKept() throws {
        var old = LifeStore.starterData()
        old.routineVersion = 0
        old.routine = LifeStore.oldStarterTitles.enumerated().map { Activity(title: $0.element, minute: 300 + $0.offset * 30) }
        try JSONEncoder().encode(old).write(to: url)
        XCTAssertTrue(LifeStore(fileURL: url).data.routine.isEmpty)

        old.routineVersion = 3
        old.routine = LifeStore.shortRoutine()
        try JSONEncoder().encode(old).write(to: url)
        XCTAssertTrue(LifeStore(fileURL: url).data.routine.isEmpty)

        old.routine.append(Activity(title: "نشاط خاص فيني", minute: 1200))
        try JSONEncoder().encode(old).write(to: url)
        XCTAssertEqual(LifeStore(fileURL: url).data.routine.count, LifeStore.shortRoutine().count + 1)
    }

    func testWeeksStartOnFriday() {
        XCTAssertEqual(Planner.week(date("2027-01-01")), 1)
        XCTAssertEqual(Planner.week(date("2027-01-07")), 1)
        XCTAssertEqual(Planner.week(date("2027-01-08")), 2)
        let days = Planner.weekDays(date("2027-01-10"))
        XCTAssertEqual(days.map { LifeStore.key($0) }.first, "2027-01-08")
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(LifeStore.weekday(days[0]), 6, "Friday")
        XCTAssertEqual(LifeStore.weekday(days[6]), 5, "Thursday")
        XCTAssertEqual(Planner.weekDays(date("2027-12-31")).count, 7)
        XCTAssertEqual(Planner.dayOfYear(date("2027-02-01")), 32)
        XCTAssertGreaterThanOrEqual(Planner.today, Planner.start)
    }

    func testWeekSummaryHasPrioritiesAndReview() {
        let store = LifeStore(fileURL: url)
        let day = date("2027-01-03")
        store.setTop3(0, "أولوية الأحد", on: day)
        store.toggleTop3(0, on: day)
        var r = WeeklyReview(); r.score = 8; r.wins = "خلصت المشروع"
        store.setReview(r, for: date("2027-01-05"))
        XCTAssertEqual(store.review(for: date("2027-01-01")).score, 8, "same planner week (1–7 Jan)")
        XCTAssertEqual(store.review(for: date("2027-01-08")).score, 0, "next week")
        let text = store.weekSummaryText(date("2027-01-02"), upTo: date("2027-01-07"))
        XCTAssertTrue(text.contains("أولوية الأحد"))
        XCTAssertTrue(text.contains("8/10"))
        XCTAssertTrue(text.contains("روتين الصبح: 0/7"))
        XCTAssertTrue(text.contains("خلصت المشروع"))
    }

    func testMorningStepsAndOptionalShower() {
        let store = LifeStore(fileURL: url)
        let d = date("2027-01-04")
        XCTAssertEqual(store.morningSteps(on: d).count, 5)
        XCTAssertEqual(store.morningEnd(on: d), 8 * 60 + 30)
        let shower = store.optionalMorning(notAddedOn: d).first!
        store.toggleMorningExtra(shower.id, on: d)
        XCTAssertEqual(store.morningSteps(on: d).count, 6)
        XCTAssertEqual(store.morningEnd(on: d), 8 * 60 + 45)
        XCTAssertEqual(store.morningSteps(on: date("2027-01-05")).count, 5, "only that day")
    }

    func testPostponeMovesToTomorrowAndCounts() {
        let store = LifeStore(fileURL: url)
        let d = date("2027-01-04"), next = date("2027-01-05")
        store.addTask("رد على الإيميلات", minutes: nil, on: d)
        store.setTop3(0, "تصميم العميل", on: d)
        store.postponeTask(store.tasks(on: d)[0], from: d)
        store.postponeTop3(0, from: d)
        XCTAssertEqual(store.tasks(on: next).first?.postponed, 1)
        XCTAssertEqual(store.top3(on: next)[0], "تصميم العميل")
        XCTAssertEqual(store.top3(on: d)[0], "")
    }

    func testDayProgressCountsTheThreeAreas() {
        let store = LifeStore(fileURL: url)
        let tue = date("2027-01-05"), wed = date("2027-01-06")
        // Tuesday is rest: morning + 3 social steps.
        XCTAssertEqual(store.dayProgress(tue).total, 1 + 3)
        // Wednesday is a gym day: + the gym.
        XCTAssertEqual(store.dayProgress(wed).total, 1 + 3 + 1)
        store.toggleMorning(on: wed)
        store.toggleSocial(store.planner.social[0].id, on: wed)
        store.toggleGym(on: wed)
        store.setTop3(0, "أهم شي", on: wed)
        store.toggleTop3(0, on: wed)
        XCTAssertEqual(store.dayProgress(wed).done, 4)
        XCTAssertEqual(store.dayProgress(wed).total, 6)
        let rep = store.weekReport(wed, upTo: date("2027-01-07"))
        XCTAssertEqual(rep.mornings, 1)
        XCTAssertEqual(rep.gym, 1)
        XCTAssertEqual(rep.days, 7)
    }

    func testEatingOutOnceAWeekAndExcuses() {
        let store = LifeStore(fileURL: url)
        let fri = date("2027-01-08"), sat = date("2027-01-09"), sun = date("2027-01-10")
        store.setAteOut(true, on: fri)
        store.setAteOut(true, excused: true, on: sat)
        XCTAssertEqual(store.outsideMeals(weekOf: sun, upTo: date("2027-01-14")), 1, "the excused one doesn't count")
        store.setAteOut(true, on: sun)
        XCTAssertEqual(store.outsideMeals(weekOf: sun, upTo: date("2027-01-14")), 2)
        XCTAssertEqual(store.weekReport(sun, upTo: date("2027-01-14")).outside, 2)
        store.setAteOut(false, on: sun)
        XCTAssertFalse(store.day(sun).ateOutExcused)
    }

    func testPriorityTimeAndNoteAndDailyWeight() {
        let store = LifeStore(fileURL: url)
        let d = date("2027-01-04")
        store.setTop3Time(1, start: 9 * 60, end: 11 * 60, on: d)
        store.setTop3Note(1, "مع العميل", on: d)
        store.setBody(on: d, weight: .some(78.4))
        let again = LifeStore(fileURL: url)
        XCTAssertEqual(again.day(d).top3Start[1], 540)
        XCTAssertEqual(again.day(d).top3End[1], 660)
        XCTAssertEqual(again.day(d).top3Notes[1], "مع العميل")
        XCTAssertEqual(again.weight(on: d), 78.4)
    }

    func testFitnessWeekFollowsGymDays() {
        let store = LifeStore(fileURL: url)
        XCTAssertEqual(store.eveningText(7), "جيم", "Saturday")
        XCTAssertEqual(store.eveningText(3), "راحة", "Tuesday")
        XCTAssertEqual(store.eveningText(6), "راحة", "Friday")
        XCTAssertTrue((1...7).allSatisfy { store.weekPlan($0).gymWorkoutID == nil })
    }

    func testProjectCheckIns() {
        let store = LifeStore(fileURL: url)
        let g = Goal(title: "مشروع", period: "2027-Q1")
        store.saveGoal(g)
        XCTAssertTrue(store.projectNeedsCheckIn(g, today: date("2027-01-04")))
        store.addCheckIn(ProjectCheckIn(goal: g.id, day: "2027-01-03", percent: 40))
        XCTAssertFalse(store.projectNeedsCheckIn(g, today: date("2027-01-05")))
        XCTAssertTrue(store.projectNeedsCheckIn(g, today: date("2027-01-06")))
        XCTAssertEqual(store.projectPercent(g, on: date("2027-01-10")), 40)
        XCTAssertEqual(store.projectPercent(g, on: date("2027-01-02")), 0)
    }

    func testOldTaskFilesStillLoad() throws {
        let json = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"قديمة","day":"2027-01-01","priority":1,"done":false}]"#
        let tasks = try JSONDecoder().decode([TaskItem].self, from: Data(json.utf8))
        XCTAssertEqual(tasks.first?.postponed, 0)
        XCTAssertNil(tasks.first?.minutes)
    }

    func testTop3AndGoalsSurviveARelaunch() {
        let a = LifeStore(fileURL: url)
        let today = Date()
        a.setTop3(0, "أهم شي", on: today)
        a.toggleTop3(0, on: today)
        a.saveGoal(Goal(title: "هدف الربع", period: Period.quarter(today), steps: [GoalStep(title: "خطوة"), GoalStep(title: "  ")]))
        a.updateMonth(Period.month(today)) { $0.habits = ["قراءة"] }
        a.toggleHabit(0, on: today)

        let b = LifeStore(fileURL: url)
        XCTAssertEqual(b.top3(on: today)[0], "أهم شي")
        XCTAssertTrue(b.day(today).top3Done[0])
        let g = b.goals(in: Period.quarter(today))
        XCTAssertEqual(g.first?.title, "هدف الربع")
        XCTAssertEqual(g.first?.steps.count, 1, "empty steps are dropped on save")
        XCTAssertTrue(b.habitDone(0, on: today))
    }

    func testRemovingAHabitKeepsTheOthersTicks() {
        let store = LifeStore(fileURL: url)
        let today = Date(), m = Period.month(today)
        store.updateMonth(m) { $0.habits = ["أ", "ب", "ج"] }
        store.toggleHabit(2, on: today)
        store.removeHabit(0, month: m)
        XCTAssertEqual(store.month(m).habits, ["ب", "ج"])
        XCTAssertTrue(store.habitDone(1, on: today), "ج moved from index 2 to 1 with its tick")
        XCTAssertFalse(store.habitDone(0, on: today))
    }

    func testWeekEndsOnSaturday() {
        let wed = date("2026-12-23")
        XCTAssertEqual(LifeStore.key(LifeStore.saturday(endingWeekOf: wed)), "2026-12-26")
        XCTAssertEqual(LifeStore.key(LifeStore.saturday(endingWeekOf: date("2026-12-26"))), "2026-12-26")
        XCTAssertEqual(LifeStore.key(LifeStore.saturday(endingWeekOf: date("2026-12-27"))), "2027-01-02")
    }

    func testFocusLineRotatesDaily() {
        let store = LifeStore(fileURL: url)
        let d = date("2027-01-10")
        store.saveGoal(Goal(title: "أ", period: Period.quarter(d)))
        store.saveGoal(Goal(title: "ب", period: Period.quarter(d)))
        let next = Calendar.current.date(byAdding: .day, value: 1, to: d)!
        XCTAssertNotNil(store.focusLine(for: d))
        XCTAssertNotEqual(store.focusLine(for: d), store.focusLine(for: next))
        XCTAssertNotEqual(FocusQuotes.line(for: d), FocusQuotes.line(for: next))
    }

    func testQuarterKeys() {
        XCTAssertEqual(Period.quarter(date("2027-02-15")), "2027-Q1")
        XCTAssertEqual(Period.quarter(date("2027-11-01")), "2027-Q4")
        XCTAssertEqual(Period.month(date("2027-03-09")), "2027-03")
    }

    func testAhdSentenceCheckIsLoose() {
        XCTAssertTrue(AhdStore.matches("والله لم افعلها", AhdStore.cleanSentence))
        XCTAssertTrue(AhdStore.isPaidSentence("والله دفعت المبلغ"))
        XCTAssertFalse(AhdStore.matches("", AhdStore.cleanSentence))
    }
}
