import SwiftUI

struct AhdHomeView: View {
    @EnvironmentObject private var store: AhdStore
    @State private var showSettings = false
    @State private var answerEarly = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if store.earlyDay != nil {
                        Button { answerEarly = true } label: {
                            AhdCard {
                                Label("جاوب على أسئلة اليوم هلق", systemImage: "moon.zzz.fill")
                                    .font(.headline)
                                    .foregroundStyle(Theme.ahd)
                                Text("لو رح تنام بدري: جاوب قبل ما تشغّل وضع النوم.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    NavigationLink {
                        AhdMoneyView()
                    } label: {
                        AhdCard {
                            HStack {
                                Text("💰 مصاريفي").font(.headline)
                                Spacer()
                                Text("اليوم: \(ahdMoney(store.spentToday))")
                                    .font(.subheadline.bold())
                            }
                            Text("هالشهر صرفت \(ahdMoney(store.spentThisMonth)) ودخلك \(ahdMoney(store.incomeThisMonth))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)

                    ForEach(store.habits) { habit in
                        AhdCard {
                            Text(habit.title)
                                .font(.headline)
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(habit.current)")
                                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                                Text("دينار")
                                    .font(.title3.bold())
                            }
                            Text(habit.step > 0
                                 ? "لو عملتها، هاد يلي رح تدفعه لـ\(store.partnerName)، والمرة يلي بعدها بتصير \(habit.current + habit.step)."
                                 : "مبلغ ثابت، بتدفعه لـ\(store.partnerName) إذا عملتها.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            if let d = habit.allowedWeekday {
                                Text("مسموح يوم \(AhdStore.weekdayName(d)) بس 🍽️")
                                    .font(.footnote.bold())
                            }
                            if habit.cleanDays > 0 {
                                Text("🔥 \(habit.cleanDays) \(habit.cleanDays == 1 ? "يوم" : "أيام") ملتزم")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Theme.ahd)
                            }
                        }
                    }

                    if let next = store.nextCheckDate {
                        Text("السؤال الجاي: \(store.dayLabel(next)) الساعة \(ahdHourText(store.checkHour))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(20)
            }
            .navigationTitle("عهد 🤝")
            .toolbar {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
            }
            .sheet(isPresented: $showSettings) {
                AhdSettingsView()
            }
            .sheet(isPresented: $answerEarly) {
                if let day = store.earlyDay {
                    AhdCheckInView(day: day)
                        .environment(\.layoutDirection, .rightToLeft)
                }
            }
            .background(Theme.bg.ignoresSafeArea())
        }
    }
}

struct AhdSettingsView: View {
    @EnvironmentObject private var store: AhdStore
    @Environment(\.dismiss) private var dismiss
    @State private var habits: [AhdHabit] = []
    @State private var checkHour = 21
    @State private var me = "barakat"

    var body: some View {
        NavigationStack {
            Form {
                Section("مين أنت؟") {
                    Picker("أنا", selection: $me) {
                        ForEach(AhdStore.people, id: \.id) { p in
                            Text(p.name).tag(p.id)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                ForEach($habits) { $habit in
                    AhdHabitEditor(habit: $habit, number: habit.id)
                }
                Section("وقت السؤال اليومي") {
                    Stepper("الساعة \(ahdHourText(checkHour))", value: $checkHour, in: 0...23)
                }
                Section {
                    Text("التغيير بيمشي على القواعد بس. المبلغ الحالي ما بيتغيّر.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الإعدادات")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        store.update(habits: habits, checkHour: checkHour, me: me)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
            }
            .onAppear {
                habits = store.habits
                checkHour = store.checkHour
                me = store.state.me ?? "barakat"
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
