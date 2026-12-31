import SwiftUI

/// "أهدافي": vision → year (one goal per life area) → quarter (3 goals) → month (focus, goals,
/// habits, book) → Saturday review. The day's three priorities live on «يومي».
struct GoalsView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var quarterShown = Period.quarterNumber(Date())
    @State private var editing: Goal?
    @State private var showVision = false
    @State private var showSettings = false

    private let today = Date()
    private var year: String { Period.year(today) }
    private var quarterKey: String { "\(year)-Q\(quarterShown)" }
    private var monthKey: String { Period.month(today) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    hero
                    quarter
                    month
                    week
                    yearGoals
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("أهدافي")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "bell.badge") }
                }
            }
            .sheet(item: $editing) { g in GoalEditor(goal: g) }
            .sheet(isPresented: $showVision) { VisionEditor() }
            .sheet(isPresented: $showSettings) { GoalReminderSettings() }
        }
    }

    // MARK: Hero — the year, its word and the vision

    private var hero: some View {
        Button { showVision = true } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(year).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                    Spacer()
                    if !life.data.goals.word.isEmpty {
                        Text(life.data.goals.word)
                            .font(.subheadline.bold())
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill(Theme.goals.opacity(0.18)))
                            .foregroundStyle(Theme.goals)
                    }
                }
                Text(life.data.goals.vision.isEmpty
                     ? "تخيّل حياتك بعد ٣ سنين واكتبها كأنها صارت. اضغط هون."
                     : life.data.goals.vision)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                if !life.data.goals.promise.isEmpty {
                    Label(life.data.goals.promise, systemImage: "hand.raised.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.goals)
                        .lineLimit(2)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.goals.opacity(0.16), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.goals.opacity(0.25)))
        }
        .buttonStyle(.plain)
    }

    // MARK: Quarter — three goals only

    private var quarter: some View {
        let list = life.goals(in: quarterKey)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "أهداف الربع")
            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { q in
                    Button { quarterShown = q } label: {
                        Text("Q\(q)")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(q == quarterShown ? Theme.goals.opacity(0.22) : Theme.card))
                            .foregroundStyle(q == quarterShown ? Theme.goals : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            CardBox {
                Text("\(Period.quarterNames[quarterShown - 1]) · \(quarterRange(quarterShown))")
                    .font(.caption).foregroundStyle(.secondary)
                if list.isEmpty {
                    Text("٣ أهداف بس للربع، كل هدف بخطوات واضحة.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(Array(list.enumerated()), id: \.element.id) { i, g in
                    GoalRow(number: i + 1, goal: g) { editing = g }
                }
                if list.count < 3 {
                    addButton("هدف للربع") { editing = Goal(title: "", period: quarterKey) }
                }
            }
        }
    }

    private func quarterRange(_ q: Int) -> String {
        "\(Period.monthNames[(q - 1) * 3]) – \(Period.monthNames[(q - 1) * 3 + 2])"
    }

    // MARK: Month — focus, goals, habits today, book

    private var month: some View {
        let plan = life.month(monthKey)
        let goals = life.goals(in: monthKey)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "شهر \(Period.monthName(today))")
            CardBox {
                NavigationLink { MonthPlanView(monthKey: monthKey) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("تركيزي هالشهر").font(.caption).foregroundStyle(.secondary)
                            Text(plan.focus.isEmpty ? "حدّد تركيز الشهر والعادات والمكافأة" : plan.focus)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(plan.focus.isEmpty ? .secondary : .primary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)

                ForEach(Array(goals.enumerated()), id: \.element.id) { i, g in
                    GoalRow(number: i + 1, goal: g) { editing = g }
                }
                if goals.count < 3 {
                    addButton("هدف للشهر") { editing = Goal(title: "", period: monthKey) }
                }
            }

            if !plan.habits.isEmpty {
                CardBox {
                    HStack {
                        Text("عادات اليوم").font(.subheadline.weight(.semibold))
                        Spacer()
                        NavigationLink { HabitGridView(monthKey: monthKey) } label: {
                            Text("جدول الشهر").font(.caption.weight(.semibold)).foregroundStyle(Theme.goals)
                        }
                    }
                    FlowChips(items: Array(plan.habits.enumerated()).map { (i, h) -> (id: Int, title: String, on: Bool) in
                        (id: i, title: h, on: life.habitDone(i, on: today))
                    }) { i in life.toggleHabit(i, on: today) }
                }
            }

            NavigationLink { BookView(monthKey: monthKey) } label: {
                CardBox {
                    HStack(spacing: 12) {
                        Image(systemName: "book.closed.fill")
                            .foregroundStyle(Theme.water)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Theme.water.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.book.title.isEmpty ? "كتاب الشهر" : plan.book.title)
                                .font(.subheadline.weight(.semibold))
                            Text(plan.book.title.isEmpty ? "ولو صفحة كل يوم" : "\(plan.book.totalPages) صفحة هالشهر")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").font(.caption).foregroundStyle(.tertiary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Week — Saturday review

    private var week: some View {
        let sat = LifeStore.saturday(endingWeekOf: today)
        let done = !life.review(for: sat).isEmpty
        let isSaturday = LifeStore.weekday(today) == 7
        return NavigationLink { WeeklyReviewView(saturday: sat) } label: {
            CardBox {
                HStack(spacing: 12) {
                    Image(systemName: done ? "checkmark.seal.fill" : "calendar.badge.clock")
                        .foregroundStyle(done ? Theme.nutrition : Theme.goals)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill((done ? Theme.nutrition : Theme.goals).opacity(0.12)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("المراجعة الأسبوعية").font(.subheadline.weight(.semibold))
                        Text(done ? "خلصت مراجعة هالأسبوع" : (isSaturday ? "اليوم السبت: وقت المراجعة" : "كل سبت: شو أنجزت، شو فاتك، وشو بتغيّر"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.left").font(.caption).foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Year — one goal per life area

    private var yearGoals: some View {
        let list = life.yearGoals(year)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "أهداف \(year) · الجوانب الستة")
            CardBox {
                ForEach(LifeArea.allCases) { area in
                    let g = list.first { $0.area == area }
                    Button {
                        editing = g ?? Goal(title: "", area: area, period: year)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: area.icon)
                                .font(.footnote)
                                .foregroundStyle(area.color)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(area.color.opacity(0.12)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(area.label).font(.caption).foregroundStyle(.secondary)
                                Text(g?.title.isEmpty == false ? g!.title : "حدّد هدف")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(g == nil ? .tertiary : .primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            if let g, !g.steps.isEmpty {
                                Text("\(g.steps.filter(\.done).count)/\(g.steps.count)")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if area != LifeArea.allCases.last { Divider().overlay(Theme.hairline) }
                }
            }
        }
    }

    private func addButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.goals)
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
    }
}

/// One goal: number, title, area, step progress.
struct GoalRow: View {
    @EnvironmentObject private var life: LifeStore
    let number: Int
    let goal: Goal
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: edit) {
                HStack(alignment: .top, spacing: 10) {
                    Text("\(number)")
                        .font(.caption.bold())
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6).fill(goal.area.color.opacity(0.2)))
                        .foregroundStyle(goal.area.color)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                        Text(goal.area.label + (goal.deadline.map { " · قبل \(shortDate($0))" } ?? ""))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !goal.steps.isEmpty {
                ForEach(goal.steps) { s in
                    Button { life.toggleStep(goal: goal.id, step: s.id) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: s.done ? "checkmark.square.fill" : "square")
                                .foregroundStyle(s.done ? goal.area.color : .secondary)
                            Text(s.title)
                                .font(.footnote)
                                .strikethrough(s.done)
                                .foregroundStyle(s.done ? .secondary : .primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if let due = s.due {
                                Text(shortDate(due)).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 32)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.track)
                        Capsule().fill(goal.area.color).frame(width: g.size.width * goal.progress)
                    }
                }
                .frame(height: 4)
                .padding(.leading, 32)
            }
        }
        .padding(.vertical, 4)
    }
}

@MainActor
func shortDate(_ key: String) -> String {
    LifeStore.date(key).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "ar")))
}

/// Tappable habit chips that wrap onto as many rows as needed.
struct FlowChips: View {
    let items: [(id: Int, title: String, on: Bool)]
    let toggle: (Int) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.id) { item in
                Button { toggle(item.id) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.on ? "checkmark.circle.fill" : "circle")
                        Text(item.title).lineLimit(1)
                    }
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(item.on ? Theme.goals.opacity(0.18) : Theme.cardHigh))
                    .foregroundStyle(item.on ? Theme.goals : .primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Editors

struct GoalEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    @State private var hasDeadline = false
    @State private var deadline = Date()

    private var isYear: Bool { !goal.period.contains("-") }
    private var exists: Bool { life.data.goals.goals.contains { $0.id == goal.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(isYear ? "هدفي بهاد الجانب" : "الهدف", text: $goal.title, axis: .vertical)
                    Picker("الجانب", selection: $goal.area) {
                        ForEach(LifeArea.allCases) { a in Label(a.label, systemImage: a.icon).tag(a) }
                    }
                    Toggle("موعد", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("قبل", selection: $deadline, displayedComponents: .date)
                    }
                }
                Section {
                    ForEach($goal.steps) { $s in
                        HStack {
                            Button { s.done.toggle() } label: {
                                Image(systemName: s.done ? "checkmark.square.fill" : "square")
                            }
                            .buttonStyle(.plain)
                            TextField("خطوة", text: $s.title)
                        }
                    }
                    .onDelete { goal.steps.remove(atOffsets: $0) }
                    if goal.steps.count < 5 {
                        Button { goal.steps.append(GoalStep(title: "")) } label: { Label("خطوة", systemImage: "plus") }
                    }
                } header: {
                    Text("خطوات الوصول")
                } footer: {
                    Text("خطوات صغيرة وواضحة. الهدف الحقيقي هو النظام اللي بتلتزم فيه، مش بس النتيجة.")
                }
                Section("ملاحظة") {
                    TextField("ليش هالهدف مهم إلك؟", text: $goal.note, axis: .vertical)
                }
                if exists {
                    Section {
                        Button("حذف الهدف", role: .destructive) {
                            life.deleteGoal(goal.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(goal.title.isEmpty ? "هدف جديد" : goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        goal.deadline = hasDeadline ? LifeStore.key(deadline) : nil
                        life.saveGoal(goal)
                        dismiss()
                    }
                    .disabled(goal.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let d = goal.deadline { hasDeadline = true; deadline = LifeStore.date(d) }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct VisionEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State private var g = GoalsData()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("وين أنت؟ شو بتشتغل؟ كيف صحتك؟ مين حواليك؟", text: $g.vision, axis: .vertical)
                        .lineLimit(5...12)
                } header: {
                    Text("طموحي: حياتي بعد ٣ سنين")
                } footer: {
                    Text("اكتبها كأنها صارت، بالتفصيل.")
                }
                Section("كلمتي لهالسنة") {
                    TextField("كلمة وحدة", text: $g.word)
                }
                Section("وعدي لنفسي") {
                    TextField("وعد واحد", text: $g.promise, axis: .vertical)
                }
                Section("٣ كلمات بتوصف النسخة الأفضل مني") {
                    TextField("مثلًا: منضبط، هادي، قوي", text: $g.bestSelf)
                }
            }
            .navigationTitle("رؤيتي")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.data.goals.vision = g.vision
                        life.data.goals.word = g.word
                        life.data.goals.promise = g.promise
                        life.data.goals.bestSelf = g.bestSelf
                        dismiss()
                    }
                }
            }
            .onAppear { g = life.data.goals }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct GoalReminderSettings: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("تذكير يومي بالهدف", isOn: $life.data.goals.reminderOn)
                    if life.data.goals.reminderOn {
                        DatePicker("الوقت", selection: minuteBinding($life.data.goals.reminderMinute), displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    Text("كل يوم جملة مختلفة وهدف مختلف من أهدافك، عشان يضل الهدف قدام عينك وما يتعوّد عليه عقلك ويتجاهله. وكل سبت الساعة ٨:٣٠ بالليل تذكير بالمراجعة.")
                }
            }
            .navigationTitle("التذكيرات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium])
    }
}

// MARK: - Month

struct MonthPlanView: View {
    @EnvironmentObject private var life: LifeStore
    let monthKey: String
    @State private var newHabit = ""

    private func binding(_ path: WritableKeyPath<MonthPlan, String>) -> Binding<String> {
        Binding(get: { life.month(monthKey)[keyPath: path] },
                set: { v in life.updateMonth(monthKey) { $0[keyPath: path] = v } })
    }

    var body: some View {
        let plan = life.month(monthKey)
        Form {
            Section("تركيزي هالشهر") {
                TextField("شو أهم شي هالشهر؟", text: binding(\.focus), axis: .vertical)
            }
            Section {
                ForEach(Array(plan.habits.enumerated()), id: \.offset) { i, h in
                    HStack {
                        Text(h)
                        Spacer()
                        Text("\(life.habitCount(i, month: monthKey)) يوم").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .onDelete { idx in idx.sorted(by: >).forEach { life.removeHabit($0, month: monthKey) } }
                if plan.habits.count < 7 {
                    HStack {
                        TextField("عادة جديدة", text: $newHabit)
                        Button("زيد") {
                            let t = newHabit.trimmingCharacters(in: .whitespaces)
                            guard !t.isEmpty else { return }
                            life.updateMonth(monthKey) { $0.habits.append(t) }
                            newHabit = ""
                        }
                        .disabled(newHabit.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            } header: {
                Text("عادات الشهر (لحد ٧)")
            } footer: {
                Text("علّم عليها كل يوم من «أهدافي» أو من جدول الشهر.")
            }
            Section("مكافأة آخر الشهر") {
                TextField("إذا التزمت، بكافئ حالي بـ…", text: binding(\.reward))
            }
        }
        .navigationTitle("خطة الشهر")
    }
}

/// Days down the side, habits across: tap a cell to tick it.
struct HabitGridView: View {
    @EnvironmentObject private var life: LifeStore
    let monthKey: String

    private var days: [Date] {
        let cal = Calendar.current
        let start = LifeStore.date(monthKey + "-01")
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        return (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        let plan = life.month(monthKey)
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text("اليوم").frame(width: 54, alignment: .leading)
                    ForEach(Array(plan.habits.enumerated()), id: \.offset) { _, h in
                        Text(h).lineLimit(2).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                    }
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)

                ForEach(days, id: \.self) { d in
                    let wd = LifeStore.weekday(d)
                    let weekend = wd == 6 || wd == 7
                    HStack(spacing: 4) {
                        Text("\(Calendar.current.component(.day, from: d)) \(["ح", "ن", "ث", "ر", "خ", "ج", "س"][wd - 1])")
                            .font(.caption.monospacedDigit())
                            .frame(width: 54, alignment: .leading)
                            .foregroundStyle(Calendar.current.isDateInToday(d) ? Theme.goals : .secondary)
                        ForEach(Array(plan.habits.indices), id: \.self) { i in
                            let on = life.habitDone(i, on: d)
                            Button { life.toggleHabit(i, on: d) } label: {
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(on ? Theme.goals : Theme.track)
                                    .frame(height: 22)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 3)
                    .background(weekend ? Theme.goals.opacity(0.05) : .clear)
                }

                HStack(spacing: 4) {
                    Text("المجموع").frame(width: 54, alignment: .leading)
                    ForEach(Array(plan.habits.indices), id: \.self) { i in
                        Text("\(life.habitCount(i, month: monthKey))").frame(maxWidth: .infinity)
                    }
                }
                .font(.caption.bold().monospacedDigit())
                .padding(.vertical, 10)
            }
            .padding(.horizontal, 16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("عادات الشهر")
        .overlay {
            if plan.habits.isEmpty {
                Text("زيد عادات من «خطة الشهر» أول.").foregroundStyle(.secondary)
            }
        }
    }
}

struct BookView: View {
    @EnvironmentObject private var life: LifeStore
    let monthKey: String
    private let today = Date()

    private func binding(_ path: WritableKeyPath<MonthBook, String>) -> Binding<String> {
        Binding(get: { life.month(monthKey).book[keyPath: path] },
                set: { v in life.updateMonth(monthKey) { $0.book[keyPath: path] = v } })
    }

    var body: some View {
        let book = life.month(monthKey).book
        let todayPages = book.pages[LifeStore.key(today)] ?? 0
        Form {
            Section("الكتاب") {
                TextField("العنوان", text: binding(\.title))
                TextField("المؤلف", text: binding(\.author))
                HStack {
                    Text("التقييم")
                    Spacer()
                    ForEach(1...5, id: \.self) { n in
                        Button {
                            life.updateMonth(monthKey) { $0.book.rating = $0.book.rating == n ? 0 : n }
                        } label: {
                            Image(systemName: n <= book.rating ? "star.fill" : "star")
                                .foregroundStyle(Theme.goals)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if Period.month(today) == monthKey {
                Section {
                    Stepper("صفحات اليوم: \(todayPages)", value: Binding(
                        get: { todayPages },
                        set: { life.setPages($0, on: today) }), in: 0...500)
                } footer: {
                    Text("عشر صفحات باليوم بتعمل كتاب كل شهر.")
                }
            }
            Section("هالشهر") {
                HStack { Text("مجموع الصفحات"); Spacer(); Text("\(book.totalPages)").monospacedDigit() }
                HStack { Text("أيام قريت فيها"); Spacer(); Text("\(book.pages.values.filter { $0 > 0 }.count)").monospacedDigit() }
            }
            Section("فكرة أو جملة بدي أحفظها") {
                TextField("…", text: binding(\.quote), axis: .vertical)
            }
        }
        .navigationTitle("كتاب الشهر")
    }
}

// MARK: - Saturday review

struct WeeklyReviewView: View {
    @EnvironmentObject private var life: LifeStore
    @State var saturday: Date
    @State private var r = WeeklyReview()

    var body: some View {
        let stats = life.weekStats(endingOn: saturday)
        let start = Calendar.current.date(byAdding: .day, value: -6, to: saturday) ?? saturday
        Form {
            Section {
                HStack {
                    Button { move(-7) } label: { Image(systemName: "chevron.right") }
                    Spacer()
                    Text("\(shortDate(LifeStore.key(start))) – \(shortDate(LifeStore.key(saturday)))")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button { move(7) } label: { Image(systemName: "chevron.left") }
                        .disabled(saturday >= LifeStore.saturday(endingWeekOf: Date()))
                }
                .buttonStyle(.plain)
            }
            Section("أرقام الأسبوع") {
                stat("الروتين", stats.routineTotal == 0 ? "—" : "\(Int(Double(stats.routineDone) / Double(stats.routineTotal) * 100))٪")
                stat("الأولويات", "\(stats.top3Done) من \(stats.top3Set)")
                stat("المهام المنجزة", "\(stats.tasksDone)")
                if !stats.missedTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("مهام فاتتك").font(.caption).foregroundStyle(.secondary)
                        ForEach(Array(stats.missedTasks.prefix(8).enumerated()), id: \.offset) { _, t in
                            Text("• \(t)").font(.footnote)
                        }
                    }
                }
            }
            Section("تقييمي للأسبوع") {
                HStack(spacing: 4) {
                    ForEach(1...10, id: \.self) { n in
                        Button { r.score = n } label: {
                            Text("\(n)")
                                .font(.caption.bold().monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(Circle().fill(n <= r.score ? Theme.goals : Theme.track))
                                .foregroundStyle(n <= r.score ? Color.black : Color.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Section("شو أنجزت؟") { TextField("الإنجازات", text: $r.wins, axis: .vertical) }
            Section("شو فاتني وليش؟") {
                TextField("اللي ما صار", text: $r.missed, axis: .vertical)
                TextField("السبب", text: $r.why, axis: .vertical)
            }
            Section("شو بغيّر بالروتين؟") { TextField("تعديل واحد واضح", text: $r.change, axis: .vertical) }
            Section("أولويتي للأسبوع الجاي") { TextField("الأهم", text: $r.nextFocus, axis: .vertical) }
        }
        .navigationTitle("مراجعة الأسبوع")
        .onAppear { r = life.review(for: saturday) }
        .onChange(of: r) { _, v in life.setReview(v, for: saturday) }
    }

    private func move(_ days: Int) {
        guard let d = Calendar.current.date(byAdding: .day, value: days, to: saturday) else { return }
        saturday = d
        r = life.review(for: d)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).monospacedDigit().foregroundStyle(.secondary) }
    }
}
