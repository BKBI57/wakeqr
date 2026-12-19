import SwiftUI

/// Add or edit one routine block.
struct ActivityEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State var activity: Activity
    let date: Date
    /// true: lives on `date` only. false: part of the weekly routine.
    @State var oneOff: Bool
    var isNew = false

    static let icons = ["circle", "alarm.fill", "moon.haze.fill", "sun.max.fill", "scalemass.fill", "figure.run",
                        "figure.mind.and.body", "dumbbell.fill", "shower.fill", "book.closed.fill", "character.bubble.fill",
                        "fork.knife", "cup.and.saucer.fill", "briefcase.fill", "laptopcomputer", "cart.fill",
                        "figure.walk", "bed.double.fill", "drop.fill", "phone.fill", "car.fill", "star.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم النشاط", text: $activity.title)
                    DatePicker("الوقت", selection: minuteBinding($activity.minute), displayedComponents: .hourAndMinute)
                    Stepper("المدة: \(activity.duration) دقيقة", value: $activity.duration, in: 5...300, step: 5)
                    TextField("وصف (اختياري)", text: $activity.details, axis: .vertical)
                }

                Section("الشكل") {
                    PhotoField(file: $activity.imageFile, icon: activity.icon)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Self.icons, id: \.self) { icon in
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(Circle().fill(activity.icon == icon ? Theme.accent.opacity(0.35) : Theme.cardHigh))
                                    .onTapGesture { activity.icon = icon }
                            }
                        }
                    }
                }

                Section {
                    if isNew {
                        Picker("يتكرر", selection: $oneOff) {
                            Text("بس \(life.dayLabel(date))").tag(true)
                            Text("كل أسبوع").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                    if !oneOff {
                        WeekdayPicker(selected: $activity.weekdays)
                    }
                    Toggle("تذكير بوقتها", isOn: $activity.reminder)
                } footer: {
                    Text(oneOff ? "هاد النشاط لـ\(life.dayLabel(date)) بس." : "بيطلع بالأيام المختارة. ما اخترت ولا يوم = كل يوم.")
                }

                if !isNew {
                    Section {
                        Button("تخطّي \(life.dayLabel(date))") { life.toggleSkip(activity, on: date); dismiss() }
                        Button("شيله من \(life.dayLabel(date)) بس", role: .destructive) {
                            life.removeActivity(activity, on: date); dismiss()
                        }
                        if !oneOff {
                            Button("احذفه من الروتين كله", role: .destructive) { life.deleteTemplate(activity); dismiss() }
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "نشاط جديد" : "تعديل")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.saveActivity(activity, on: date, oneOff: oneOff)
                        dismiss()
                    }
                    .disabled(activity.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Sunday … Saturday toggles.
struct WeekdayPicker: View {
    @Binding var selected: [Int]
    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { wd in
                let on = selected.contains(wd)
                Text(["أحد", "إثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"][wd - 1])
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(RoundedRectangle(cornerRadius: 10).fill(on ? Theme.accent : Theme.cardHigh))
                    .foregroundStyle(on ? .black : .primary)
                    .onTapGesture {
                        if on { selected.removeAll { $0 == wd } } else { selected.append(wd); selected.sort() }
                    }
            }
        }
    }
}

/// The weekly routine templates: reorder, edit, delete.
struct RoutineManagerView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editing: Activity?
    @State private var adding = false

    var body: some View {
        List {
            Section {
                ForEach(life.data.routine) { a in
                    HStack(spacing: 12) {
                        Thumb(file: a.imageFile, icon: a.icon, size: 36)
                        VStack(alignment: .leading) {
                            Text(a.title).font(.subheadline.weight(.semibold))
                            Text("\(a.timeText) · \(a.duration) د · \(days(a))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if a.reminder { Image(systemName: "bell.fill").font(.caption).foregroundStyle(Theme.warning) }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { editing = a }
                }
                .onMove { life.data.routine.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { life.data.routine.remove(atOffsets: $0) }
            } footer: {
                Text("الترتيب بالوقت. إذا نشاطين بنفس الوقت، بيمشوا حسب ترتيب هالقائمة (اسحب لتغيّره).")
            }
        }
        .navigationTitle("الروتين الثابت")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editing) { a in ActivityEditor(activity: a, date: Date(), oneOff: false) }
        .sheet(isPresented: $adding) {
            ActivityEditor(activity: Activity(title: "", minute: 9 * 60), date: Date(), oneOff: false, isNew: true)
        }
    }

    private func days(_ a: Activity) -> String {
        a.weekdays.isEmpty || a.weekdays.count == 7 ? "كل يوم" : a.weekdays.map { LifeStore.weekdayName($0) }.joined(separator: "، ")
    }
}

/// Sunday → Saturday: what each day holds. Editing here changes every week.
struct WeekView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editingDay: Int?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(1...7, id: \.self) { wd in
                    let p = life.weekPlan(wd)
                    let today = LifeStore.weekday(Date()) == wd
                    Button { editingDay = wd } label: {
                        CardBox {
                            HStack {
                                Text(LifeStore.weekdayName(wd)).font(.headline)
                                if today { Text("اليوم").font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Capsule().fill(Theme.accent)).foregroundStyle(.black) }
                                Spacer()
                                Image(systemName: "pencil").foregroundStyle(.secondary)
                            }
                            row("figure.run", Theme.fitness, p.morningWorkout.isEmpty ? "—" : p.morningWorkout)
                            row("dumbbell.fill", Theme.fitness, life.workout(p.gymWorkoutID)?.name ?? "بدون جيم")
                            if !p.recovery.isEmpty { row("heart.fill", Theme.waist, p.recovery) }
                            if !p.nutrition.isEmpty { row("fork.knife", Theme.nutrition, p.nutrition) }
                            if !p.priorities.isEmpty { row("star.fill", Theme.carbs, p.priorities) }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("جدول الأسبوع")
        .sheet(item: Binding(get: { editingDay.map { IdentInt(id: $0) } }, set: { editingDay = $0?.id })) { d in
            WeekdayEditor(weekday: d.id)
        }
    }

    private func row(_ icon: String, _ tint: Color, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.caption).foregroundStyle(tint).frame(width: 18)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
        }
    }
}

struct IdentInt: Identifiable { let id: Int }

struct WeekdayEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let weekday: Int
    @State private var plan = WeekdayPlan()

    var body: some View {
        NavigationStack {
            Form {
                Section("تمرين الصبح") { TextField("مثلًا: كور + تنفّس ١٥ د", text: $plan.morningWorkout, axis: .vertical) }
                Section("الجيم") {
                    Picker("تمرين الجيم", selection: $plan.gymWorkoutID) {
                        Text("بدون جيم").tag(UUID?.none)
                        ForEach(life.data.workouts) { w in Text(w.name).tag(Optional(w.id)) }
                    }
                }
                Section("استشفاء") { TextField("إطالة، مشي، نوم بدري…", text: $plan.recovery, axis: .vertical) }
                Section("خطة الأكل") { TextField("مثلًا: غدا رز ودجاج", text: $plan.nutrition, axis: .vertical) }
                Section("أولويات اليوم") { TextField("أهم شي بهاليوم", text: $plan.priorities, axis: .vertical) }
            }
            .navigationTitle(LifeStore.weekdayName(weekday))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") { life.setWeekPlan(weekday, plan); dismiss() }
                }
            }
            .onAppear { plan = life.weekPlan(weekday) }
        }
    }
}

/// Temporary changes for one date (doesn't touch the weekly plan).
struct DayPlanEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let date: Date
    @State private var morning = ""
    @State private var gymID: UUID?
    @State private var gymOff = false
    @State private var note = ""

    var body: some View {
        let week = life.weekPlan(LifeStore.weekday(date))
        NavigationStack {
            Form {
                Section {
                    TextField(week.morningWorkout.isEmpty ? "تمرين الصبح" : week.morningWorkout, text: $morning, axis: .vertical)
                } header: { Text("تمرين الصبح") } footer: { Text("فاضي = حسب جدول الأسبوع") }

                Section("الجيم") {
                    Toggle("بدون جيم هاليوم", isOn: $gymOff)
                    if !gymOff {
                        Picker("التمرين", selection: $gymID) {
                            Text("حسب الأسبوع (\(life.workout(week.gymWorkoutID)?.name ?? "بدون"))").tag(UUID?.none)
                            ForEach(life.data.workouts) { w in Text(w.name).tag(Optional(w.id)) }
                        }
                    }
                }
                Section("ملاحظة لهاليوم") { TextField("أي شي بدك تتذكره", text: $note, axis: .vertical) }
            }
            .navigationTitle("خطة \(life.dayLabel(date))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.updateDay(date) { d in
                            let m = morning.trimmingCharacters(in: .whitespacesAndNewlines)
                            d.morningWorkout = m.isEmpty ? nil : m
                            d.gymOff = gymOff
                            d.gymWorkoutID = gymOff ? nil : gymID
                            d.note = note
                        }
                        dismiss()
                    }
                }
            }
            .onAppear {
                let d = life.day(date)
                morning = d.morningWorkout ?? ""
                gymID = d.gymWorkoutID
                gymOff = d.gymOff
                note = d.note
            }
        }
    }
}

/// Today's (or tomorrow's) tasks with priorities; leftovers from earlier days on top.
struct TasksCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var newTitle = ""
    @State private var priority: Priority = .medium

    var body: some View {
        let tasks = life.tasks(on: date)
        let overdue = Calendar.current.isDateInToday(date) ? life.overdueTasks(before: date) : []
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "مهام \(life.dayLabel(date))")
            CardBox {
                if !life.day(date).note.isEmpty {
                    Label(life.day(date).note, systemImage: "note.text").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(overdue) { t in
                    HStack {
                        Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.warning)
                        Text(t.title).font(.subheadline)
                        Spacer()
                        Button("لليوم") { life.moveTask(t, to: date) }.font(.caption.bold())
                        Button { life.deleteTask(t) } label: { Image(systemName: "xmark") }.font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                ForEach(tasks) { t in
                    HStack(spacing: 10) {
                        Button { life.toggleTask(t) } label: {
                            Image(systemName: t.done ? "checkmark.square.fill" : "square")
                                .font(.title3).foregroundStyle(t.done ? Theme.accent : .secondary)
                        }
                        .buttonStyle(.plain)
                        Text(t.title).font(.subheadline).strikethrough(t.done).foregroundStyle(t.done ? .secondary : .primary)
                        Spacer()
                        priorityDot(t.priority)
                    }
                    .contextMenu {
                        ForEach(Priority.allCases, id: \.self) { p in
                            Button(p.label) {
                                if let i = life.data.tasks.firstIndex(where: { $0.id == t.id }) { life.data.tasks[i].priority = p }
                            }
                        }
                        Button("انقلها لبكرا") {
                            life.moveTask(t, to: Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date)
                        }
                        Button("احذف", role: .destructive) { life.deleteTask(t) }
                    }
                }
                if tasks.isEmpty && overdue.isEmpty {
                    Text("ما في مهام. اكتب أهم شي لازم يصير \(life.dayLabel(date)).").font(.subheadline).foregroundStyle(.secondary)
                }
                Divider()
                HStack(spacing: 8) {
                    TextField("مهمة جديدة", text: $newTitle).onSubmit(add)
                    Menu {
                        Picker("الأهمية", selection: $priority) {
                            ForEach(Priority.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                    } label: { priorityDot(priority).padding(6) }
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2) }
                        .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func add() {
        life.addTask(newTitle, priority: priority, on: date)
        newTitle = ""
    }

    private func priorityDot(_ p: Priority) -> some View {
        Text(p.label)
            .font(.caption2.bold())
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Capsule().fill([Theme.neutral, Theme.warning, Theme.danger][p.rawValue].opacity(0.25)))
            .foregroundStyle([Theme.neutral, Theme.warning, Theme.danger][p.rawValue])
    }
}

/// Targets plus the selected day's measurements.
struct StatsEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let date: Date
    @State private var t = Targets()
    @State private var weight = 0.0
    @State private var waist = 0.0
    @State private var steps = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberField(title: "الوزن", value: $weight, unit: "كغ")
                    NumberField(title: "الخصر", value: $waist, unit: "سم")
                    IntField(title: "الخطوات", value: $steps)
                } header: { Text("قياسات \(life.dayLabel(date))") } footer: {
                    Text("الوزن الصبح بعد الحمام وقبل الفطور. فاضي = ما انقاس.")
                }
                Section("الأهداف اليومية") {
                    NumberField(title: "السعرات", value: $t.calories, unit: "kcal")
                    NumberField(title: "البروتين", value: $t.protein, unit: "غ")
                    NumberField(title: "الكربوهيدرات", value: $t.carbs, unit: "غ")
                    NumberField(title: "الدهون", value: $t.fat, unit: "غ")
                    IntField(title: "الخطوات", value: $t.steps)
                    IntField(title: "كاسات المي", value: $t.waterGlasses)
                }
                Section("الجسم") {
                    NumberField(title: "الطول", value: $t.heightCm, unit: "سم")
                    NumberField(title: "الوزن المبدئي", value: $t.referenceWeight, unit: "كغ")
                }
            }
            .navigationTitle("الأرقام")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.data.targets = t
                        life.setBody(on: date, weight: .some(weight > 0 ? weight : nil),
                                     waist: .some(waist > 0 ? waist : nil),
                                     steps: .some(steps > 0 ? steps : nil))
                        dismiss()
                    }
                }
            }
            .onAppear {
                t = life.data.targets
                let e = life.bodyEntry(on: date)
                weight = e?.weight ?? 0
                waist = e?.waist ?? 0
                steps = e?.steps ?? 0
            }
        }
    }
}
