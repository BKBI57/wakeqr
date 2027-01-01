import SwiftUI

// MARK: - Shared bits

/// A card with a title row, used by every block of the day page.
struct PlannerCard<Content: View>: View {
    var title: String
    var icon: String
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.subheadline).foregroundStyle(Theme.accent)
                Text(title).font(.headline)
                Spacer()
                if let trailing {
                    Text(trailing).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline))
    }
}

/// A round tick.
struct TickCircle: View {
    let on: Bool
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            Circle().strokeBorder(on ? Theme.done : Color.white.opacity(0.25), lineWidth: 2)
            if on {
                Circle().fill(Theme.done)
                Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.black)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Expected time: a small chip that opens a menu of durations.
struct MinutesChip: View {
    let minutes: Int
    let set: (Int) -> Void
    static let options = [15, 30, 45, 60, 90, 120, 180, 240]

    var body: some View {
        Menu {
            ForEach(Self.options, id: \.self) { m in Button(durationText(m)) { set(m) } }
            Button("بدون وقت") { set(0) }
        } label: {
            Text(minutes > 0 ? durationText(minutes) : "+ وقت")
                .font(.caption2.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(minutes > 0 ? Theme.accent.opacity(0.16) : Theme.track))
                .foregroundStyle(minutes > 0 ? Theme.accentSoft : .secondary)
        }
    }
}

/// The day's ring: everything ticked ÷ everything planned.
struct ProgressRing: View {
    let done: Int
    let total: Int
    var body: some View {
        let f = total == 0 ? 0 : Double(done) / Double(total)
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 9)
            Circle().trim(from: 0, to: f)
                .stroke(LinearGradient(colors: [Theme.accent, Theme.done], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int((f * 100).rounded()))٪").font(.title3.bold().monospacedDigit())
                Text("\(done) من \(total)").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(width: 86, height: 86)
    }
}

// MARK: - Header

struct TodayHeader: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date

    var body: some View {
        let p = life.dayProgress(date)
        let kind = life.dayKind(date)
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Calendar.current.component(.day, from: date))")
                        .font(.system(size: 50, weight: .bold, design: .rounded)).monospacedDigit()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LifeStore.weekdayName(LifeStore.weekday(date))).font(.title3.bold())
                        Text("\(Period.monthName(date)) \(Period.year(date))").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text("الربع \(Period.quarterNumber(date)) · الأسبوع \(Planner.week(date)) · اليوم \(Planner.dayOfYear(date)) من \(Planner.daysInYear(date))")
                    .font(.caption).foregroundStyle(.secondary)
                Menu {
                    ForEach(DayKind.allCases) { k in
                        Button { life.setDayKind(k, on: date) } label: { Label(k.label, systemImage: k.icon) }
                    }
                    Button("رجّعه حسب الجدول") { life.setDayKind(nil, on: date) }
                    Divider()
                    Toggle("وضع الامتحانات (كل الأيام دراسة)", isOn: $life.data.planner.studyMode)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: kind.icon)
                        Text(kind.label + (life.planner.studyMode && kind == .study ? " · امتحانات" : ""))
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(Theme.accent.opacity(0.16)))
                    .foregroundStyle(Theme.accentSoft)
                }
            }
            Spacer(minLength: 0)
            ProgressRing(done: p.done, total: p.total)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Theme.accent.opacity(0.16), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.accent.opacity(0.18)))
    }
}

/// On a possible university day: "is there uni today?"
struct UniQuestionCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("عندك دوام جامعة \(life.dayLabel(date))؟", systemImage: "graduationcap.fill")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                answer("آه، جامعة", .university, filled: true)
                answer("لا، شغل", .work, filled: false)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.accent.opacity(0.12)))
    }

    private func answer(_ title: String, _ k: DayKind, filled: Bool) -> some View {
        Button { life.setDayKind(k, on: date) } label: {
            Text(title).font(.subheadline.bold())
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(filled ? Theme.accent : Theme.cardHigh))
                .foregroundStyle(filled ? Color.black : Color.white)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Layer 1: morning

struct MorningCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var open = UserDefaults.standard.bool(forKey: "morningOpen")
    @State private var editing = false

    var body: some View {
        let rec = life.day(date)
        let steps = life.morningSteps(on: date)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button { life.toggleMorning(on: date) } label: { TickCircle(on: rec.morningDone, size: 34) }
                    .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 2) {
                    Text("روتين الصبح").font(.headline)
                    Text("\(clock(life.planner.morningStart)) – \(clock(life.morningEnd(on: date))) · \(steps.count) خطوات")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { withAnimation(.snappy) { open.toggle() } } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.bold())
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)
            }
            weekDots
            if open {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(steps, id: \.step.id) { item in
                        stepRow(item.step, item.start)
                    }
                }
                let extras = life.optionalMorning(notAddedOn: date)
                if !extras.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(extras) { s in
                            Button { life.toggleMorningExtra(s.id, on: date) } label: {
                                Label("\(s.title) \(s.minutes) د", systemImage: "plus")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Capsule().strokeBorder(Theme.accent.opacity(0.5)))
                                    .foregroundStyle(Theme.accentSoft)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button { editing = true } label: {
                    Label("عدّل الروتين والأوقات", systemImage: "slider.horizontal.3").font(.caption.weight(.semibold))
                }
                .foregroundStyle(Theme.accentSoft)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(rec.morningDone ? Theme.done.opacity(0.10) : Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(rec.morningDone ? Theme.done.opacity(0.35) : Theme.hairline))
        .sheet(isPresented: $editing) { MorningEditor() }
    }

    /// The week's commitment: one dot per day of this week, the count, and the streak.
    private var weekDots: some View {
        let days = life.weekDates(date)
        let today = Calendar.current.startOfDay(for: Date())
        let doneCount = days.filter { $0 <= today && life.day($0).morningDone }.count
        let passed = max(days.filter { $0 <= today }.count, 1)
        let streak = life.morningStreak(until: min(date, today))
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                let done = life.day(d).morningDone
                let future = d > today
                VStack(spacing: 4) {
                    Circle()
                        .fill(done ? Theme.done : (future ? Color.clear : Theme.track))
                        .overlay(Circle().strokeBorder(future ? Theme.track : .clear, lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                    Text(["ح", "ن", "ث", "ر", "خ", "ج", "س"][LifeStore.weekday(d) - 1])
                        .font(.caption2)
                        .foregroundStyle(Calendar.current.isDate(d, inSameDayAs: date) ? Color.white : Color.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(doneCount)/\(passed)").font(.subheadline.bold().monospacedDigit())
                Text(streak > 0 ? "🔥 \(streak) ورا بعض" : "هالأسبوع").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(width: 84, alignment: .trailing)
        }
    }

    private func stepRow(_ s: MorningStep, _ start: Int) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(clock(start)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(s.title).font(.subheadline)
                let detail = life.morningDetail(s, on: date)
                if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            if s.optional {
                Button { life.toggleMorningExtra(s.id, on: date) } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } else {
                Text("\(s.minutes) د").font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Layer 2: execution

struct ExecutionCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var plan = ""
    @State private var top = ["", "", ""]
    @State private var newTask = ""
    @State private var newMinutes = 0
    @FocusState private var focus: Field?
    enum Field: Hashable { case plan, top(Int), task }

    var body: some View {
        let mins = life.plannedMinutes(on: date)
        PlannerCard(title: "تنفيذ اليوم", icon: "checklist",
                    trailing: mins.total > 0 ? "\(durationText(mins.done)) من \(durationText(mins.total))" : nil) {
            VStack(alignment: .leading, spacing: 6) {
                Text("خطتي التقريبية").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("شو بدي أعمل اليوم؟ فكرة عامة بس…", text: $plan, axis: .vertical)
                    .lineLimit(2...5)
                    .font(.subheadline)
                    .focused($focus, equals: .plan)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardHigh))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("أهم ٣ أولويات").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(0..<3, id: \.self) { i in topRow(i) }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("مهام إضافية").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if Calendar.current.isDateInToday(date) {
                    ForEach(life.overdueTasks(before: date)) { t in overdueRow(t) }
                }
                ForEach(life.tasks(on: date)) { t in taskRow(t) }
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill").foregroundStyle(Theme.accent)
                    TextField("مهمة جديدة", text: $newTask)
                        .font(.subheadline)
                        .focused($focus, equals: .task)
                        .submitLabel(.done)
                        .onSubmit(addTask)
                    MinutesChip(minutes: newMinutes) { newMinutes = $0 }
                }
                .padding(.top, 6)
            }

            let left = life.unfinishedCount(on: date)
            if left > 0 && (isEvening || date < Calendar.current.startOfDay(for: Date())) {
                Button { life.postponeAllUnfinished(from: date) } label: {
                    Label("\(left) ما خلصوا · انقلهم لبكرا", systemImage: "arrow.uturn.left")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.warning.opacity(0.16)))
                        .foregroundStyle(Theme.warning)
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear(perform: load)
        .onChange(of: date) { old, _ in commit(old); load() }
        .onChange(of: focus) { _, _ in commit(date) }
        .onDisappear { commit(date) }
    }

    private var isEvening: Bool { Calendar.current.component(.hour, from: Date()) >= 20 }

    private func load() {
        plan = life.day(date).plan
        top = life.top3(on: date)
    }

    private func commit(_ d: Date) {
        if plan != life.day(d).plan { life.updateDay(d) { $0.plan = plan } }
        for i in 0..<3 where top[i] != life.top3(on: d)[i] { life.setTop3(i, top[i], on: d) }
    }

    private func addTask() {
        life.addTask(newTask, minutes: newMinutes > 0 ? newMinutes : nil, on: date)
        newTask = ""
        newMinutes = 0
    }

    private func topRow(_ i: Int) -> some View {
        let rec = life.day(date)
        let done = rec.top3Done[i]
        let empty = top[i].trimmingCharacters(in: .whitespaces).isEmpty
        return HStack(spacing: 10) {
            Button { commit(date); life.toggleTop3(i, on: date) } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(done ? Theme.done : Theme.cardHigh)
                    if done { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.black) }
                    else { Text("\(i + 1)").font(.caption.bold()).foregroundStyle(Theme.accentSoft) }
                }
                .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .disabled(empty)
            TextField(["أهم شي اليوم", "الثاني", "الثالث"][i], text: $top[i])
                .font(.subheadline.weight(.medium))
                .strikethrough(done)
                .foregroundStyle(done ? .secondary : .primary)
                .focused($focus, equals: .top(i))
                .submitLabel(.done)
            if !empty {
                MinutesChip(minutes: rec.top3Minutes[i]) { life.setTop3Minutes(i, $0, on: date) }
                if !done {
                    Menu {
                        Button { commit(date); life.postponeTop3(i, from: date); load() } label: {
                            Label("أجّل لبكرا", systemImage: "arrow.uturn.left")
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.caption).foregroundStyle(.secondary).frame(width: 24, height: 28)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func taskRow(_ t: TaskItem) -> some View {
        HStack(spacing: 10) {
            Button { life.toggleTask(t) } label: { TickCircle(on: t.done, size: 24) }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 1) {
                Text(t.title).font(.subheadline).strikethrough(t.done).foregroundStyle(t.done ? .secondary : .primary)
                if t.postponed > 0 {
                    Text("تأجلت \(t.postponed) مرة").font(.caption2).foregroundStyle(Theme.warning)
                }
            }
            Spacer()
            MinutesChip(minutes: t.minutes ?? 0) { life.setTaskMinutes(t, $0 > 0 ? $0 : nil) }
            Menu {
                if !t.done {
                    Button { life.postponeTask(t, from: date) } label: { Label("أجّل لبكرا", systemImage: "arrow.uturn.left") }
                }
                Button(role: .destructive) { life.deleteTask(t) } label: { Label("احذف", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").font(.caption).foregroundStyle(.secondary).frame(width: 24, height: 28)
            }
        }
        .padding(.vertical, 4)
    }

    private func overdueRow(_ t: TaskItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.warning)
            Text(t.title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Button("لليوم") { life.postponeTask(t, from: LifeStore.date(t.day)); life.moveTask(t, to: date) }
                .font(.caption.bold())
            Button { life.deleteTask(t) } label: { Image(systemName: "xmark") }.font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - The rest of the day

struct PeriodsCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var editing: DayPeriod?
    @State private var editingPeriods = false

    var body: some View {
        let kind = life.dayKind(date)
        let rec = life.day(date)
        PlannerCard(title: "باقي اليوم", icon: "clock", trailing: kind.label) {
            VStack(spacing: 0) {
                ForEach(life.periods(on: date)) { p in
                    row(p, done: rec.periodDone.contains(p.id))
                    if p.id != life.periods(on: date).last?.id {
                        Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 40)
                    }
                }
            }
            Button { editingPeriods = true } label: {
                Label("عدّل فترات يوم \(kind.label)", systemImage: "slider.horizontal.3").font(.caption.weight(.semibold))
            }
            .foregroundStyle(Theme.accentSoft)
        }
        .sheet(item: $editing) { p in PeriodPlanSheet(period: p, date: date) }
        .sheet(isPresented: $editingPeriods) { PeriodsEditor(kind: kind) }
    }

    private func isNow(_ p: DayPeriod) -> Bool {
        guard Calendar.current.isDateInToday(date) else { return false }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return m >= p.start && m < p.end
    }

    private func row(_ p: DayPeriod, done: Bool) -> some View {
        let plan = life.periodPlan(p, on: date)
        let now = isNow(p)
        return HStack(alignment: .top, spacing: 12) {
            Button { life.togglePeriod(p, on: date) } label: { TickCircle(on: done, size: 26) }
                .buttonStyle(.plain)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(p.title).font(.subheadline.weight(.semibold))
                    if now {
                        Text("هسا").font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Theme.accent)).foregroundStyle(.black)
                    }
                }
                Text(plan.isEmpty ? "اضغط واكتب شو بدك تعمل" : plan)
                    .font(.caption)
                    .foregroundStyle(plan.isEmpty ? .tertiary : .secondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Text(p.timeText).font(.caption.monospacedDigit()).foregroundStyle(now ? Theme.accentSoft : .secondary)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { editing = p }
    }
}

/// What to do in one period: for this day only, or every week on this weekday.
struct PeriodPlanSheet: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let period: DayPeriod
    let date: Date
    @State private var text = ""
    @State private var everyWeek = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("مثلًا: تصميم العميل، ردود الإيميلات…", text: $text, axis: .vertical).lineLimit(2...6)
                } header: { Text("\(period.title) · \(period.timeText)") }
                Section {
                    Toggle("كل \(LifeStore.weekdayName(LifeStore.weekday(date)))", isOn: $everyWeek)
                } footer: {
                    Text(everyWeek ? "بيصير جزء من جدولك الأسبوعي وبينزل لحاله كل أسبوع." : "لهاليوم بس.")
                }
            }
            .navigationTitle("شو بدك تعمل؟")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.setPeriodPlan(text.trimmingCharacters(in: .whitespacesAndNewlines), period, on: date, everyWeek: everyWeek)
                        dismiss()
                    }
                }
            }
            .onAppear { text = life.periodPlan(period, on: date) }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Projects (quarter goals), pinned

struct ProjectsCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var checking: Goal?

    var body: some View {
        let goals = life.goals(in: Period.quarter(date))
        PlannerCard(title: "مشاريع الربع", icon: "flag.checkered", trailing: goals.isEmpty ? nil : "قيس كل ٣ أيام") {
            if goals.isEmpty {
                Text("حط ٣ أهداف للربع من صفحة «الربع»، وبتصير هون مشاريعك اللي بتقيسها.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(goals) { g in
                let pct = life.projectPercent(g, on: date)
                let due = life.projectNeedsCheckIn(g, today: Date())
                Button { checking = g } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(g.title).font(.subheadline.weight(.medium)).lineLimit(1)
                            Spacer()
                            if due {
                                Text("قيس").font(.caption2.bold())
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.warning.opacity(0.2))).foregroundStyle(Theme.warning)
                            }
                            Text("\(pct)٪").font(.subheadline.bold().monospacedDigit())
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.track)
                                Capsule().fill(Theme.accent).frame(width: geo.size.width * CGFloat(pct) / 100)
                            }
                        }
                        .frame(height: 6)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(item: $checking) { g in CheckInSheet(goal: g) }
    }
}

struct CheckInSheet: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    @State private var percent = 0.0
    @State private var note = ""
    @State private var withFriend = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("\(Int(percent))٪").font(.largeTitle.bold().monospacedDigit())
                        Slider(value: $percent, in: 0...100, step: 5)
                    }
                } header: { Text("وين صرت بـ«\(goal.title)»؟") }
                Section {
                    TextField("شو عملت من آخر مرة؟", text: $note, axis: .vertical)
                    Toggle("قستها مع صاحبي", isOn: $withFriend)
                }
                let history = life.checkIns(goal.id).suffix(5).reversed()
                if !history.isEmpty {
                    Section("آخر القياسات") {
                        ForEach(Array(history)) { c in
                            HStack {
                                Text(shortDate(c.day)).font(.caption.monospacedDigit())
                                Text(c.note).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                Spacer()
                                if c.withFriend { Image(systemName: "person.2.fill").font(.caption2).foregroundStyle(.secondary) }
                                Text("\(c.percent)٪").font(.caption.bold())
                            }
                        }
                    }
                }
            }
            .navigationTitle("قياس المشروع")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.addCheckIn(ProjectCheckIn(goal: goal.id, day: LifeStore.key(Date()), percent: Int(percent),
                                                       note: note, withFriend: withFriend))
                        dismiss()
                    }
                }
            }
            .onAppear { percent = Double(life.projectPercent(goal, on: Date())) }
        }
    }
}
