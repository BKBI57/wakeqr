import SwiftUI

/// A time-of-day picker bound to "minutes after midnight".
struct MinuteTimePicker: View {
    let title: String
    @Binding var minute: Int
    var body: some View {
        DatePicker(title, selection: Binding(
            get: { Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); minute = (c.hour ?? 0) * 60 + (c.minute ?? 0) }
        ), displayedComponents: .hourAndMinute)
    }
}

// MARK: - Morning routine

struct MorningEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var start = 360
    @State private var steps: [MorningStep] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    MinuteTimePicker(title: "بيبلش الساعة", minute: $start)
                    HStack {
                        Text("بيخلص تقريبًا")
                        Spacer()
                        Text(clock(start + steps.filter { !$0.optional }.reduce(0) { $0 + $1.minutes }))
                            .foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                Section {
                    ForEach($steps) { $s in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("الخطوة", text: $s.title).font(.body.weight(.medium))
                            TextField("تفاصيل (اختياري)", text: $s.details).font(.caption)
                            Stepper("\(s.minutes) دقيقة", value: $s.minutes, in: 5...120, step: 5).font(.subheadline)
                            Toggle("إضافة اختيارية (بضيفها لما بدي)", isOn: $s.optional).font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { steps.remove(atOffsets: $0) }
                    .onMove { steps.move(fromOffsets: $0, toOffset: $1) }
                    Button { steps.append(MorningStep(title: "", minutes: 15)) } label: { Label("زيد خطوة", systemImage: "plus") }
                } header: { Text("الخطوات بالترتيب") } footer: {
                    Text("الخطوات ورا بعض: إذا غيّرت مدة وحدة، اللي بعدها بيتحرك. الاختيارية (زي الاستحمام) بتطلع كزر + بالكرت وبتضيفها على اليوم اللي بدك.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("روتين الصبح")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.data.planner.morningStart = start
                        life.data.planner.morning = steps.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
                        dismiss()
                    }
                }
            }
            .onAppear {
                start = life.planner.morningStart
                steps = life.planner.morning
            }
        }
    }
}

// MARK: - Periods of a kind of day

struct PeriodsEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State var kind: DayKind
    @State private var periods: [DayPeriod] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("نوع اليوم", selection: $kind) {
                        ForEach(DayKind.allCases) { k in Text(k.label).tag(k) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    ForEach($periods) { $p in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("اسم الفترة", text: $p.title).font(.body.weight(.medium))
                            MinuteTimePicker(title: "من", minute: $p.start)
                            MinuteTimePicker(title: "لـ", minute: $p.end)
                            Toggle("إذا فاضية، خد تمرين المسا من اللياقة", isOn: $p.fromFitness).font(.caption)
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { periods.remove(atOffsets: $0) }
                    Button {
                        let last = periods.map(\.end).max() ?? 510
                        periods.append(DayPeriod(title: "", start: last, end: min(last + 60, 1439)))
                    } label: { Label("زيد فترة", systemImage: "plus") }
                } header: { Text("فترات يوم \(kind.label) (بعد روتين الصبح)") } footer: {
                    Text("كل فترة بيجيك منبه صغير ببدايتها فيه شو كاتب إنك بدك تعمل.")
                }
            }
            .navigationTitle("فترات اليوم")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("حفظ") { store(); dismiss() } }
            }
            .onAppear { periods = life.periods(kind) }
            .onChange(of: kind) { old, new in
                store(old)
                periods = life.periods(new)
            }
        }
    }

    private func store(_ k: DayKind? = nil) {
        let clean = periods.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { p -> DayPeriod in var x = p; if x.end <= x.start { x.end = min(x.start + 30, 1439) }; return x }
        life.data.planner.periods[(k ?? kind).rawValue] = clean.sorted { $0.start < $1.start }
    }
}

// MARK: - The weekly schedule

/// Per weekday: what to do in each period. It lands on every matching day by itself.
struct WeekPlanEditor: View {
    @EnvironmentObject private var life: LifeStore

    var body: some View {
        List {
            Section {
                ForEach(1...7, id: \.self) { wd in
                    NavigationLink { WeekdayPeriodsEditor(weekday: wd) } label: {
                        HStack {
                            Text(LifeStore.weekdayName(wd)).font(.headline)
                            Spacer()
                            let uni = life.planner.uniDays.contains(wd)
                            Text(uni ? "جامعة أو شغل" : "شغل").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } footer: {
                Text("اكتب لكل يوم شو بتعمل بكل فترة. روتين الصبح ٦:٠٠–٨:٣٠ نفسه كل يوم.")
            }
        }
        .navigationTitle("جدول الأسبوع")
    }
}

struct WeekdayPeriodsEditor: View {
    @EnvironmentObject private var life: LifeStore
    let weekday: Int
    @State private var kind: DayKind = .work

    var body: some View {
        Form {
            Section {
                Picker("نوع اليوم", selection: $kind) {
                    ForEach(DayKind.allCases) { k in Text(k.label).tag(k) }
                }
                .pickerStyle(.segmented)
            } footer: { Text("لكل نوع يوم فتراته. عبّي اللي بتحتاجه.") }
            ForEach(life.periods(kind)) { p in
                Section("\(p.title) · \(p.timeText)") {
                    TextField(p.fromFitness ? life.eveningText(weekday) : "شو بتعمل بهالفترة؟", text: binding(p), axis: .vertical)
                }
            }
        }
        .navigationTitle(LifeStore.weekdayName(weekday))
        .onAppear { kind = life.planner.uniDays.contains(weekday) ? .university : .work }
    }

    private func binding(_ p: DayPeriod) -> Binding<String> {
        let key = "\(weekday)|\(p.id.uuidString)"
        return Binding(get: { life.planner.weekPlan[key] ?? "" },
                       set: { life.data.planner.weekPlan[key] = $0.isEmpty ? nil : $0 })
    }
}

// MARK: - Everything in one place

struct PlannerSettingsView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var newHoliday = Date()
    @State private var showMorning = false
    @State private var showPeriods = false

    var body: some View {
        Form {
            Section {
                Button { showMorning = true } label: { Label("روتين الصبح", systemImage: "sunrise.fill") }
                Button { showPeriods = true } label: { Label("فترات اليوم", systemImage: "clock") }
                NavigationLink { WeekPlanEditor() } label: { Label("جدول الأسبوع", systemImage: "calendar") }
            }
            Section {
                ForEach(1...7, id: \.self) { wd in
                    Toggle(LifeStore.weekdayName(wd), isOn: Binding(
                        get: { life.planner.uniDays.contains(wd) },
                        set: { on in
                            var d = Set(life.planner.uniDays)
                            if on { d.insert(wd) } else { d.remove(wd) }
                            life.data.planner.uniDays = d.sorted()
                        }))
                }
            } header: { Text("أيام ممكن يكون فيها جامعة") } footer: {
                Text("بهالأيام التطبيق بيسألك الصبح: «عندك دوام؟». باقي الأيام شغل.")
            }
            Section {
                Toggle("وضع الامتحانات", isOn: $life.data.planner.studyMode)
            } footer: { Text("كل الأيام بتصير فترات دراسة. روتين الصبح ما بيتغيّر.") }
            Section {
                Toggle("تذكير الصبح (اكتب أهم ٣)", isOn: $life.data.planner.morningReminder)
                if life.planner.morningReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.morningReminderMinute) }
                Toggle("تذكير ببداية كل فترة", isOn: $life.data.planner.periodReminders)
                Toggle("تذكير آخر الليل (شو خلص؟)", isOn: $life.data.planner.nightReminder)
                if life.planner.nightReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.nightMinute) }
                Toggle("مراجعة الأسبوع كل جمعة (نغمة خاصة)", isOn: $life.data.planner.reviewReminder)
                if life.planner.reviewReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.reviewMinute) }
            } header: { Text("المنبهات") } footer: {
                Text("كلها بتوقف لحالها وقت منبه الصحيان، وبترجع بعده.")
            }
            Section {
                ForEach(life.planner.holidays.sorted(), id: \.self) { h in
                    Text(shortDate(h) + " · " + LifeStore.weekdayName(LifeStore.weekday(LifeStore.date(h))))
                }
                .onDelete { idx in
                    let sorted = life.planner.holidays.sorted()
                    let remove = Set(idx.map { sorted[$0] })
                    life.data.planner.holidays.removeAll { remove.contains($0) }
                }
                HStack {
                    DatePicker("", selection: $newHoliday, displayedComponents: .date).labelsHidden()
                    Spacer()
                    Button("زيد إجازة") {
                        let k = LifeStore.key(newHoliday)
                        if !life.planner.holidays.contains(k) { life.data.planner.holidays.append(k) }
                    }
                }
            } header: { Text("الإجازات") } footer: { Text("حددها كل ربع. يوم الإجازة بياخد فترات «إجازة».") }
        }
        .navigationTitle("إعدادات يومي")
        .sheet(isPresented: $showMorning) { MorningEditor() }
        .sheet(isPresented: $showPeriods) { PeriodsEditor(kind: .work) }
    }
}

