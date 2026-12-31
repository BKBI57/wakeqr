import SwiftUI
import Charts

/// Fitness, kept simple: the week, each day with its morning and evening session in plain words.
/// Gym programs and weight logging are one tap further, for when you want them.
struct FitnessView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editingDay: Int?
    private let today = Calendar.current.startOfDay(for: Date())

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("اضغط على أي يوم لتعدّل تمرينه.")
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
                    if let gym = life.gymWorkout(for: today) {
                        NavigationLink { WorkoutSessionView(workout: gym, date: today) } label: {
                            HStack {
                                Label("سجّل أوزان جيم اليوم: \(gym.name)", systemImage: "play.circle.fill")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                            }
                            .foregroundStyle(.black)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.fitness))
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(1...7, id: \.self) { wd in dayCard(wd) }
                    NavigationLink { GymProgramsView() } label: {
                        CardBox {
                            HStack(spacing: 12) {
                                Image(systemName: "dumbbell.fill")
                                    .foregroundStyle(Theme.fitness)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(Theme.fitness.opacity(0.12)))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("برامج الجيم وتسجيل الأوزان").font(.subheadline.weight(.semibold))
                                    Text("\(life.data.workouts.count) برامج").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.left").font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("اللياقة")
            .sheet(item: Binding(get: { editingDay.map { IdentInt(id: $0) } }, set: { editingDay = $0?.id })) { d in
                WeekdayEditor(weekday: d.id)
            }
        }
    }

    private func dayCard(_ wd: Int) -> some View {
        let p = life.weekPlan(wd)
        let isToday = LifeStore.weekday(today) == wd
        return Button { editingDay = wd } label: {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 4) {
                    Text(LifeStore.weekdayName(wd)).font(.subheadline.bold())
                    if isToday {
                        Text("اليوم").font(.caption2.bold())
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(Theme.fitness)).foregroundStyle(.black)
                    }
                }
                .frame(width: 62)
                VStack(alignment: .leading, spacing: 8) {
                    session("sunrise.fill", Theme.fitness, "الصبح", p.morningWorkout.isEmpty ? "—" : p.morningWorkout)
                    session("moon.stars.fill", Theme.progress, "المسا", life.eveningText(wd))
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(isToday ? Theme.fitness.opacity(0.10) : Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isToday ? Theme.fitness.opacity(0.6) : Theme.hairline))
        }
        .buttonStyle(.plain)
    }

    private func session(_ icon: String, _ tint: Color, _ label: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).font(.caption).foregroundStyle(tint).frame(width: 16).padding(.top, 2)
            Text(label).font(.caption.bold()).foregroundStyle(tint).frame(width: 34, alignment: .leading)
            Text(text).font(.subheadline).multilineTextAlignment(.leading)
        }
    }
}

/// The gym programs (what used to be the main fitness screen).
struct GymProgramsView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var newWorkout = false
    @State private var newWorkoutName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(life.data.workouts) { w in
                    NavigationLink { WorkoutEditor(workoutID: w.id) } label: { workoutRow(w) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("برامج الجيم")
        .toolbar { Button { newWorkout = true } label: { Image(systemName: "plus") } }
        .alert("برنامج جديد", isPresented: $newWorkout) {
            TextField("اسم البرنامج", text: $newWorkoutName)
            Button("زيد") {
                let n = newWorkoutName.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { life.updateWorkout(Workout(name: n)) }
                newWorkoutName = ""
            }
            Button("إلغاء", role: .cancel) { newWorkoutName = "" }
        }
    }

    private func workoutRow(_ w: Workout) -> some View {
        CardBox {
            HStack(spacing: 12) {
                Thumb(file: w.exercises.first?.imageFile, icon: "dumbbell.fill", tint: Theme.fitness, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(w.name).font(.headline)
                    let days = (1...7).filter { life.weekPlan($0).gymWorkoutID == w.id }.map { LifeStore.weekdayName($0) }
                    Text("\(w.exercises.count) تمارين · \(days.isEmpty ? "مش بالجدول" : days.joined(separator: "، "))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.left").foregroundStyle(.secondary)
            }
        }
    }
}

/// Edit one program: name, exercises (add, edit, reorder, delete), delete program.
struct WorkoutEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let workoutID: UUID
    @State private var editing: Exercise?
    @State private var adding = false

    private var workout: Workout? { life.workout(workoutID) }

    var body: some View {
        List {
            if let w = workout {
                Section {
                    TextField("اسم البرنامج", text: Binding(get: { w.name }, set: { var x = w; x.name = $0; life.updateWorkout(x) }))
                        .font(.headline)
                    NavigationLink { WorkoutSessionView(workout: w, date: Calendar.current.startOfDay(for: Date())) } label: {
                        Label("سجّل جلسة اليوم", systemImage: "play.circle.fill").foregroundStyle(Theme.fitness)
                    }
                }
                Section("التمارين") {
                    ForEach(w.exercises) { e in
                        HStack(spacing: 12) {
                            Thumb(file: e.imageFile, icon: e.icon, tint: Theme.fitness, size: 40)
                            VStack(alignment: .leading) {
                                Text(e.name).font(.subheadline.weight(.semibold))
                                Text("\(e.sets)×\(e.reps) · \(e.weight > 0 ? fmt(e.weight) + " كغ" : "حدد الوزن") · راحة \(e.restSeconds) ث")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { editing = e }
                    }
                    .onMove { var x = w; x.exercises.move(fromOffsets: $0, toOffset: $1); life.updateWorkout(x) }
                    .onDelete { var x = w; x.exercises.remove(atOffsets: $0); life.updateWorkout(x) }
                    Button { adding = true } label: { Label("زيد تمرين", systemImage: "plus") }
                }
                Section {
                    Button("احذف البرنامج", role: .destructive) { life.deleteWorkout(w); dismiss() }
                }
            }
        }
        .navigationTitle(workout?.name ?? "")
        .toolbar { EditButton() }
        .sheet(item: $editing) { e in ExerciseEditor(exercise: e) { save($0) } }
        .sheet(isPresented: $adding) { ExerciseEditor(exercise: Exercise(name: "")) { save($0) } }
    }

    private func save(_ e: Exercise) {
        guard var w = workout else { return }
        if let i = w.exercises.firstIndex(where: { $0.id == e.id }) { w.exercises[i] = e } else { w.exercises.append(e) }
        life.updateWorkout(w)
    }
}

struct ExerciseEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var exercise: Exercise
    let onSave: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم التمرين", text: $exercise.name)
                    Stepper("المجموعات: \(exercise.sets)", value: $exercise.sets, in: 1...10)
                    Stepper("التكرارات: \(exercise.reps)", value: $exercise.reps, in: 1...50)
                    NumberField(title: "الوزن المخطط", value: $exercise.weight, unit: "كغ")
                    Stepper("الراحة: \(exercise.restSeconds) ث", value: $exercise.restSeconds, in: 15...600, step: 15)
                    TextField("ملاحظات (التكنيك، الإعدادات…)", text: $exercise.notes, axis: .vertical)
                }
                Section("صورة التمرين") { PhotoField(file: $exercise.imageFile, icon: exercise.icon) }
            }
            .navigationTitle(exercise.name.isEmpty ? "تمرين جديد" : exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") { onSave(exercise); dismiss() }
                        .disabled(exercise.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// A gym session for one date: every exercise with last time vs this time.
struct WorkoutSessionView: View {
    @EnvironmentObject private var life: LifeStore
    let workout: Workout
    let date: Date

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(life.workout(workout.id)?.exercises ?? workout.exercises) { e in
                    NavigationLink { ExerciseLogView(exerciseID: e.id, date: date) } label: { card(e) }
                        .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(workout.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func card(_ e: Exercise) -> some View {
        let prev = life.previousLog(for: e.id, before: date)
        let now = life.log(for: e.id, on: date)
        return CardBox {
            HStack(spacing: 12) {
                Thumb(file: e.imageFile, icon: e.icon, tint: Theme.fitness, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(e.name).font(.headline)
                    Text("الخطة: \(e.sets)×\(e.reps)\(e.weight > 0 ? " على " + fmt(e.weight) + " كغ" : "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: now == nil ? "circle" : "checkmark.circle.fill")
                    .font(.title2).foregroundStyle(now == nil ? .secondary : Theme.fitness)
            }
            HStack(alignment: .top) {
                summary("آخر مرة", prev)
                summary(Calendar.current.isDateInToday(date) ? "اليوم" : "هالجلسة", now)
            }
        }
    }

    private func summary(_ title: String, _ log: ExerciseLog?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2.bold()).foregroundStyle(.secondary)
            Text(log.map(setsText) ?? "—").font(.caption.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

func setsText(_ log: ExerciseLog) -> String {
    log.sets.map { "\(fmt($0.weight))×\($0.reps)" }.joined(separator: "  ")
}

/// Log the actual sets for one exercise on one date; shows last session, suggestion and chart.
struct ExerciseLogView: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let exerciseID: UUID
    let date: Date
    @State private var rows: [Row] = []
    @State private var loaded = false

    struct Row: Identifiable { let id = UUID(); var weight: Double; var reps: Int }
    private var sets: [SetLog] { rows.map { SetLog(weight: $0.weight, reps: $0.reps) } }

    var body: some View {
        let e = life.exercise(exerciseID) ?? Exercise(name: "")
        let prev = life.previousLog(for: exerciseID, before: date)
        let history = life.logs(for: exerciseID)
        Form {
            Section {
                HStack(spacing: 12) {
                    Thumb(file: e.imageFile, icon: e.icon, tint: Theme.fitness, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("الخطة: \(e.sets)×\(e.reps)\(e.weight > 0 ? " على " + fmt(e.weight) + " كغ" : "")").font(.subheadline)
                        Text("راحة \(e.restSeconds) ثانية").font(.caption).foregroundStyle(.secondary)
                        if !e.notes.isEmpty { Text(e.notes).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }

            Section("آخر جلسة") {
                if let prev {
                    Text("\(LifeStore.shortDate(LifeStore.date(prev.day))): \(setsText(prev))").font(.subheadline.monospacedDigit())
                } else {
                    Text("هاي أول جلسة مسجّلة لهالتمرين").foregroundStyle(.secondary)
                }
                if let tip = LifeStore.overloadSuggestion(exercise: e, last: prev) {
                    Label(tip, systemImage: "arrow.up.circle.fill").font(.footnote).foregroundStyle(Theme.nutrition)
                }
            }

            Section {
                ForEach($rows) { $row in
                    HStack(spacing: 10) {
                        Text("\((rows.firstIndex { $0.id == row.id } ?? 0) + 1)")
                            .font(.headline.monospacedDigit()).frame(width: 22)
                        NumberField(title: "كغ", value: $row.weight)
                        Stepper("\(row.reps) تكرار", value: $row.reps, in: 0...50)
                            .font(.subheadline.monospacedDigit())
                    }
                }
                .onDelete { rows.remove(atOffsets: $0) }
                Button { rows.append(Row(weight: rows.last?.weight ?? e.weight, reps: rows.last?.reps ?? e.reps)) } label: {
                    Label("زيد مجموعة", systemImage: "plus")
                }
            } header: { Text("جلسة \(life.dayLabel(date))") } footer: {
                compareText(prev: prev)
            }

            if history.count >= 2 {
                Section("التقدّم (أعلى وزن بكل جلسة)") {
                    Chart(history) { log in
                        LineMark(x: .value("اليوم", LifeStore.date(log.day)), y: .value("كغ", log.topWeight))
                            .foregroundStyle(Theme.fitness)
                        PointMark(x: .value("اليوم", LifeStore.date(log.day)), y: .value("كغ", log.topWeight))
                            .foregroundStyle(Theme.fitness)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                    .environment(\.layoutDirection, .leftToRight)   // time runs left → right
                }
            }
        }
        .navigationTitle(e.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("حفظ") {
                life.saveLog(exerciseID: exerciseID, on: date, sets: sets)
                dismiss()
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            // Start from what was logged today, else last session's weights, else the plan.
            if let now = life.log(for: exerciseID, on: date) {
                rows = now.sets.map { Row(weight: $0.weight, reps: $0.reps) }
            } else if let prev {
                rows = prev.sets.prefix(max(e.sets, 1)).map { Row(weight: $0.weight, reps: 0) }
                while rows.count < e.sets { rows.append(Row(weight: rows.last?.weight ?? e.weight, reps: 0)) }
            } else {
                rows = (0..<max(e.sets, 1)).map { _ in Row(weight: e.weight, reps: 0) }
            }
        }
    }

    private func compareText(prev: ExerciseLog?) -> Text {
        let current = ExerciseLog(day: "", exerciseID: exerciseID, sets: sets.filter { $0.reps > 0 })
        guard let prev, !current.sets.isEmpty else {
            return Text("التكرار ٠ = المجموعة ما انعملت. الوزن ما بيزيد لحاله — إنت بتقرر.")
        }
        let dv = current.volume - prev.volume
        let dw = current.topWeight - prev.topWeight
        return Text("مقارنة بآخر مرة: أعلى وزن \(dw >= 0 ? "+" : "")\(fmt(dw)) كغ · الحجم \(dv >= 0 ? "+" : "")\(fmt(dv, 0)) كغ")
    }
}
