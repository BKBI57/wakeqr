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

// MARK: - Social media steps

struct SocialEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var steps: [SocialStep] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach($steps) { $s in TextField("الخطوة", text: $s.title) }
                        .onDelete { steps.remove(atOffsets: $0) }
                        .onMove { steps.move(fromOffsets: $0, toOffset: $1) }
                    Button { steps.append(SocialStep(title: "")) } label: { Label("زيد خطوة", systemImage: "plus") }
                } header: { Text("خطوات كل يوم (بدون وقت)") }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("سوشيال ميديا")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.data.planner.social = steps.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
                        dismiss()
                    }
                }
            }
            .onAppear { steps = life.planner.social }
        }
    }
}

// MARK: - Settings

struct PlannerSettingsView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var showMorning = false
    @State private var showSocial = false

    /// Saturday first, the way the week is read.
    private let order = [7, 1, 2, 3, 4, 5, 6]

    var body: some View {
        Form {
            Section {
                Button { showMorning = true } label: { Label("روتين الصبح", systemImage: "sunrise.fill") }
                Button { showSocial = true } label: { Label("خطوات السوشيال ميديا", systemImage: "video.fill") }
            }
            Section {
                ForEach(order, id: \.self) { wd in
                    Toggle(LifeStore.weekdayName(wd), isOn: Binding(
                        get: { life.planner.gymDays.contains(wd) },
                        set: { on in
                            var d = Set(life.planner.gymDays)
                            if on { d.insert(wd) } else { d.remove(wd) }
                            life.data.planner.gymDays = d.sorted()
                        }))
                }
                Stepper("أكل من برا: \(life.planner.outsideMealsPerWeek) بالأسبوع", value: $life.data.planner.outsideMealsPerWeek, in: 0...7)
            } header: { Text("أيام الجيم") } footer: {
                Text("الباقي راحة. الأكل من برا أكثر من المسموح بينحسب تقصير، إلا إذا علّمت «بعذر».")
            }
            Section {
                Toggle("تذكير الصبح (اكتب أهم ٣)", isOn: $life.data.planner.morningReminder)
                if life.planner.morningReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.morningReminderMinute) }
                Toggle("تذكير لما يبلش وقت كل أولوية", isOn: $life.data.planner.periodReminders)
                Toggle("تذكير آخر الليل (علّم على يومك)", isOn: $life.data.planner.nightReminder)
                if life.planner.nightReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.nightMinute) }
                Toggle("مراجعة الأسبوع كل جمعة (نغمة خاصة)", isOn: $life.data.planner.reviewReminder)
                if life.planner.reviewReminder { MinuteTimePicker(title: "الساعة", minute: $life.data.planner.reviewMinute) }
            } header: { Text("المنبهات") } footer: {
                Text("كلها بتوقف لحالها وقت منبه الصحيان، وبترجع بعده.")
            }
        }
        .navigationTitle("إعدادات يومي")
        .sheet(isPresented: $showMorning) { MorningEditor() }
        .sheet(isPresented: $showSocial) { SocialEditor() }
    }
}
