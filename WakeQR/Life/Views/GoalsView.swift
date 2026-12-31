import SwiftUI

/// Planner pages for the year, the quarter and the month (shown inside «يومي»).

/// Small helper shared by the pages.
@MainActor
private func addLink(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Label(title, systemImage: "plus")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.goals)
    }
    .buttonStyle(.plain)
    .padding(.top, 2)
}

@MainActor
private func chevronRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
    CardBox {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            Image(systemName: "chevron.left").font(.caption).foregroundStyle(.tertiary)
        }
    }
}

// MARK: Year

struct YearPage: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editing: Goal?
    @State private var showVision = false
    private var year: String { Period.year(Planner.today) }

    var body: some View {
        let g = life.data.goals
        let list = life.yearGoals(year)
        VStack(alignment: .leading, spacing: 22) {
            Button { showVision = true } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("هالمفكرة لـ").font(.caption).foregroundStyle(.secondary)
                            Text(g.owner.isEmpty ? "اسمك" : g.owner).font(.headline)
                        }
                        Spacer()
                        Text(year).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    labeled("كلمتي لـ\(year)", g.word, "كلمة وحدة للسنة")
                    labeled("وعدي لنفسي", g.promise, "وعد واحد")
                    labeled("طموحي: آخر \(year)", g.vision, "تخيّل حياتك آخر السنة واكتبها كأنها صارت")
                    labeled("٣ كلمات توصف النسخة الأفضل مني", g.bestSelf, "مثلًا: منضبط، هادي، قوي")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Theme.goals.opacity(0.18), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
                )
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.goals.opacity(0.25)))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "آلية المفكرة")
                CardBox(padding: 14) {
                    step(1, "احلم", "تخيّل آخر السنة واكتبها", "مرة")
                    step(2, "حدّد", "هدف لكل جانب من حياتك", "السنة")
                    step(3, "قسّم", "٣ أهداف بس كل ربع", "كل ربع")
                    step(4, "خطّط", "حوّل هدف الربع لخطوات الشهر", "كل شهر")
                    step(5, "نفّذ", "أهم ٣ أولويات وخلّص مهامك", "كل يوم")
                    step(6, "راجع", "شو أنجزت وشو بتغيّر", "كل سبت")
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "أهدافي لـ\(year) · الجوانب الستة")
                CardBox {
                    ForEach(LifeArea.allCases) { area in
                        let goal = list.first { $0.area == area }
                        areaRow(area, goal)
                        if area != LifeArea.allCases.last { Divider().overlay(Theme.hairline) }
                    }
                }
            }
        }
        .sheet(item: $editing) { g in GoalEditor(goal: g) }
        .sheet(isPresented: $showVision) { VisionEditor() }
    }

    private func labeled(_ title: String, _ value: String, _ placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.bold())
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 4).fill(Theme.goals.opacity(0.85)))
                .foregroundStyle(.black)
            Text(value.isEmpty ? placeholder : value)
                .font(.subheadline)
                .foregroundStyle(value.isEmpty ? .tertiary : .primary)
                .multilineTextAlignment(.leading)
                .lineLimit(4)
        }
    }

    private func step(_ n: Int, _ title: String, _ text: String, _ when: String) -> some View {
        HStack(spacing: 10) {
            Text("\(n)")
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Circle().fill(n == 6 ? Theme.cardHigh : Theme.goals.opacity(0.9)))
                .foregroundStyle(n == 6 ? Color.white : Color.black)
            Text(title).font(.subheadline.bold())
            Text(text).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            Spacer()
            Text(when).font(.caption2).foregroundStyle(.tertiary)
        }
    }

    private func areaRow(_ area: LifeArea, _ goal: Goal?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { editing = goal ?? Goal(title: "", area: area, period: year) } label: {
                HStack(spacing: 12) {
                    Image(systemName: area.icon)
                        .font(.footnote)
                        .foregroundStyle(area.color)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(area.color.opacity(0.12)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(area.label).font(.caption).foregroundStyle(.secondary)
                        Text(goal.map { $0.title } ?? "حدّد هدف")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(goal == nil ? .tertiary : .primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer()
                    if let d = goal?.deadline {
                        Text(shortDate(d)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if let goal, !goal.steps.isEmpty {
                ForEach(goal.steps) { s in
                    Button { life.toggleStep(goal: goal.id, step: s.id) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: s.done ? "checkmark.square.fill" : "square")
                                .foregroundStyle(s.done ? area.color : .secondary)
                            Text(s.title).font(.footnote).strikethrough(s.done)
                                .foregroundStyle(s.done ? .secondary : .primary)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 42)
                }
            }
        }
    }
}

// MARK: Quarter

struct QuarterPage: View {
    @EnvironmentObject private var life: LifeStore
    @State private var quarter = Period.quarterNumber(Planner.today)
    @State private var editing: Goal?
    private var year: String { Period.year(Planner.today) }

    var body: some View {
        let key = "\(year)-Q\(quarter)"
        let list = life.goals(in: key)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { q in
                    Button { quarter = q } label: {
                        Text("Q\(q)")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(q == quarter ? Theme.goals.opacity(0.22) : Theme.card))
                            .foregroundStyle(q == quarter ? Theme.goals : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("أهداف \(Period.quarterNames[quarter - 1])").font(.title3.bold())
                Text("\(Period.monthNames[(quarter - 1) * 3]) – \(Period.monthNames[(quarter - 1) * 3 + 2]) \(year) · ٣ أهداف للربع، والخطوات اللي بتوصلك لها")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(list.enumerated()), id: \.element.id) { i, g in
                CardBox { GoalRow(number: i + 1, goal: g) { editing = g } }
            }
            if list.count < 3 {
                CardBox {
                    addLink("الهدف \(list.count + 1)") { editing = Goal(title: "", period: key) }
                }
            }
        }
        .sheet(item: $editing) { g in GoalEditor(goal: g) }
    }
}

// MARK: Month

struct MonthPage: View {
    @EnvironmentObject private var life: LifeStore
    @State private var month = Planner.today
    @State private var editing: Goal?

    var body: some View {
        let key = Period.month(month)
        let plan = life.month(key)
        let goals = life.goals(in: key)
        let quarterGoals = life.goals(in: Period.quarter(month))
        let isCurrent = Period.month(Planner.today) == key
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.right") }
                    .disabled(Period.month(month) == Period.month(Planner.start))
                Spacer()
                VStack(spacing: 2) {
                    Text("\(Period.monthName(month)) \(Period.year(month))").font(.title2.bold())
                    Text("\(Period.quarterNames[Period.quarterNumber(month) - 1]) · الشهر \(Calendar.current.component(.month, from: month))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.left") }
            }
            .font(.headline)
            .foregroundStyle(Theme.goals)

            NavigationLink { MonthPlanView(monthKey: key) } label: {
                chevronRow(icon: "scope", tint: Theme.goals, title: "تركيزي هالشهر",
                           subtitle: plan.focus.isEmpty ? "حدّد تركيز الشهر، التواريخ المهمة والمكافأة" : plan.focus)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "أهداف \(Period.monthName(month))")
                CardBox {
                    if goals.isEmpty {
                        Text("استخرج أهداف الشهر من أهداف الربع.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(Array(goals.enumerated()), id: \.element.id) { i, g in
                        GoalRow(number: i + 1, goal: g) { editing = g }
                        if let n = g.serves, quarterGoals.indices.contains(n - 1) {
                            Text("يخدم هدف الربع \(n): \(quarterGoals[n - 1].title)")
                                .font(.caption2).foregroundStyle(Theme.goals).padding(.leading, 32)
                        }
                    }
                    if goals.count < 3 {
                        addLink("هدف للشهر") { editing = Goal(title: "", period: key) }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "عادات \(Period.monthName(month))", trailing: AnyView(
                    NavigationLink { HabitGridView(monthKey: key) } label: {
                        Text("الجدول").font(.caption.weight(.semibold)).foregroundStyle(Theme.goals)
                    }))
                CardBox {
                    if plan.habits.isEmpty {
                        NavigationLink { MonthPlanView(monthKey: key) } label: {
                            Text("اكتب لحد ٧ عادات بدك تلتزم فيها هالشهر").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    } else if isCurrent {
                        Text("علّم على عادات اليوم").font(.caption).foregroundStyle(.secondary)
                        FlowChips(items: Array(plan.habits.enumerated()).map { (i, h) -> (id: Int, title: String, on: Bool) in
                            (id: i, title: h, on: life.habitDone(i, on: Date()))
                        }) { i in life.toggleHabit(i, on: Date()) }
                    } else {
                        ForEach(Array(plan.habits.enumerated()), id: \.offset) { i, h in
                            HStack {
                                Text(h).font(.subheadline)
                                Spacer()
                                Text("\(life.habitCount(i, month: key)) يوم").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !plan.dates.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "تواريخ مهمة")
                    CardBox {
                        Text(plan.dates).font(.subheadline)
                    }
                }
            }

            NavigationLink { BookView(monthKey: key) } label: {
                chevronRow(icon: "book.closed.fill", tint: Theme.water,
                           title: plan.book.title.isEmpty ? "قراءة \(Period.monthName(month))" : plan.book.title,
                           subtitle: plan.book.title.isEmpty ? "عشر صفحات باليوم بتعمل كتاب كل شهر" : "\(plan.book.totalPages) صفحة هالشهر")
            }
            .buttonStyle(.plain)

            if !plan.reward.isEmpty {
                Label("مكافأة آخر الشهر: \(plan.reward)", systemImage: "gift.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.goals)
            }
        }
        .sheet(item: $editing) { g in GoalEditor(goal: g) }
    }

    private func shift(_ months: Int) {
        if let d = Calendar.current.date(byAdding: .month, value: months, to: month) { month = max(Planner.start, d) }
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
    private var isMonth: Bool { goal.period.count == 7 && !goal.period.contains("Q") }
    /// The quarter goals of the quarter this month belongs to.
    private var quarterGoals: [Goal] {
        guard isMonth else { return [] }
        return life.goals(in: Period.quarter(LifeStore.date(goal.period + "-01")))
    }
    private var exists: Bool { life.data.goals.goals.contains { $0.id == goal.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(isYear ? "هدفي بهاد الجانب" : "الهدف", text: $goal.title, axis: .vertical)
                    Picker("الجانب", selection: $goal.area) {
                        ForEach(LifeArea.allCases) { a in Label(a.label, systemImage: a.icon).tag(a) }
                    }
                    if isMonth && !quarterGoals.isEmpty {
                        Picker("يخدم هدف الربع", selection: $goal.serves) {
                            Text("—").tag(Int?.none)
                            ForEach(Array(quarterGoals.enumerated()), id: \.offset) { i, q in
                                Text("\(i + 1). \(q.title)").tag(Optional(i + 1))
                            }
                        }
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
                            if let due = s.due {
                                DatePicker("قبل", selection: Binding(get: { LifeStore.date(due) },
                                                                    set: { s.due = LifeStore.key($0) }),
                                           displayedComponents: .date)
                                    .labelsHidden()
                                Button { s.due = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                                    .buttonStyle(.plain)
                            } else {
                                Button { s.due = LifeStore.key(Planner.today) } label: {
                                    Image(systemName: "calendar.badge.plus").foregroundStyle(Theme.goals)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .onDelete { goal.steps.remove(atOffsets: $0) }
                    if goal.steps.count < (isYear ? 3 : 5) {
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
                Section("هالمفكرة لـ") {
                    TextField("الاسم", text: $g.owner)
                }
                Section {
                    TextField("وين أنت؟ شو بتشتغل؟ كيف صحتك؟ شو أنجزت؟", text: $g.vision, axis: .vertical)
                        .lineLimit(5...12)
                } header: {
                    Text("طموحي: حياتي آخر \(Period.year(Planner.today))")
                } footer: {
                    Text("اكتبها كأنها صارت، بالتفصيل.")
                }
                Section("كلمتي لـ\(Period.year(Planner.today))") {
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
                        life.data.goals.owner = g.owner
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
            Section("تواريخ مهمة") {
                TextField("مثلًا: ١٥ — موعد دكتور", text: binding(\.dates), axis: .vertical)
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
                stat("العادات", "\(stats.habitTicks) من \(stats.habitSlots)")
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
            Section {
                ShareLink(item: life.weekSummaryText(endingOn: saturday)) {
                    Label("ابعت المراجعة كنص", systemImage: "square.and.arrow.up")
                }
            } footer: {
                Text("كل شي بتكتبه محفوظ على تلفونك. هاد الزر بيطلّع الأسبوع كله كنص: ابعته لحالك على واتساب، أو الصقه بمحادثة مع Claude عشان نراجعه سوا.")
            }
        }
        .navigationTitle("مراجعة الأسبوع")
        .toolbar {
            ShareLink(item: life.weekSummaryText(endingOn: saturday)) {
                Image(systemName: "square.and.arrow.up")
            }
        }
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
