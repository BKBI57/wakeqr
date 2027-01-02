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
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Calendar.current.component(.day, from: date))")
                        .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LifeStore.weekdayName(LifeStore.weekday(date))).font(.title3.bold())
                        Text("\(Period.monthName(date)) \(Period.year(date))").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text("الربع \(Period.quarterNumber(date)) · الأسبوع \(Planner.week(date)) · اليوم \(Planner.dayOfYear(date)) من \(Planner.daysInYear(date))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            ProgressRing(done: p.done, total: p.total)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Theme.accent.opacity(0.16), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.accent.opacity(0.18)))
    }
}

// MARK: - Quarter projects, pinned at the top

struct ProjectsBox: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var checking: Goal?

    var body: some View {
        let goals = life.goals(in: Period.quarter(date))
        let colors = Theme.projectColors
        let tint = colors[((life.planner.projectsColor % colors.count) + colors.count) % colors.count]
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("مشاريع الربع", systemImage: "flag.checkered").font(.subheadline.bold()).foregroundStyle(tint)
                Spacer()
                Button { life.data.planner.projectsColor += 1 } label: {
                    Image(systemName: "paintpalette.fill").font(.subheadline).foregroundStyle(tint)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(tint.opacity(0.15)))
                }
                .buttonStyle(.plain)
            }
            if goals.isEmpty {
                Text("حط ٣ مشاريع للربع من صفحة «الربع»").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(goals) { g in
                let pct = life.projectPercent(g, on: date)
                let due = life.projectNeedsCheckIn(g, today: Date())
                Button { checking = g } label: {
                    HStack(spacing: 10) {
                        Text(g.title).font(.footnote.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        if due {
                            Text("قيس").font(.caption2.bold())
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(Theme.warning.opacity(0.2))).foregroundStyle(Theme.warning)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.track)
                                Capsule().fill(tint).frame(width: geo.size.width * CGFloat(pct) / 100)
                            }
                        }
                        .frame(width: 70, height: 6)
                        Text("\(pct)٪").font(.caption.bold().monospacedDigit()).frame(width: 38, alignment: .trailing)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(tint.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint.opacity(0.45), lineWidth: 1.5))
        .sheet(item: $checking) { g in CheckInSheet(goal: g) }
    }
}

// MARK: - The three personal blocks (compact)

/// A small collapsible block: tick or count on the right, a chevron to open it.
struct CompactBlock<Header: View, Content: View>: View {
    let icon: String
    let title: String
    let subtitle: String
    let done: Bool
    @Binding var open: Bool
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                header
                VStack(alignment: .leading, spacing: 1) {
                    Label(title, systemImage: icon).font(.subheadline.bold()).labelStyle(.titleAndIcon)
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Button { withAnimation(.snappy) { open.toggle() } } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)
            }
            if open { content }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(done ? Theme.done.opacity(0.09) : Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(done ? Theme.done.opacity(0.3) : Theme.hairline))
    }
}

/// Seven small dots for the week (Friday → Thursday) and a "x/7" count.
struct WeekDots: View {
    let days: [Date]
    let isDone: (Date) -> Bool
    let label: String

    var body: some View {
        let today = Calendar.current.startOfDay(for: Date())
        HStack(spacing: 6) {
            ForEach(days, id: \.self) { d in
                Circle()
                    .fill(isDone(d) ? Theme.done : (d > today ? Color.clear : Theme.track))
                    .overlay(Circle().strokeBorder(d > today ? Theme.track : .clear, lineWidth: 1))
                    .frame(width: 9, height: 9)
            }
            Text(label).font(.caption2.bold().monospacedDigit()).foregroundStyle(.secondary)
        }
    }
}

struct MorningCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var open = UserDefaults.standard.bool(forKey: "morningOpen")
    @State private var editing = false

    var body: some View {
        let rec = life.day(date)
        let steps = life.morningSteps(on: date)
        let days = life.weekDates(date)
        let count = days.filter { life.day($0).morningDone }.count
        let streak = life.morningStreak(until: min(date, Calendar.current.startOfDay(for: Date())))
        CompactBlock(icon: "sunrise.fill", title: "روتين الصبح",
                     subtitle: "\(clock(life.planner.morningStart))–\(clock(life.morningEnd(on: date)))" + (streak > 1 ? " · 🔥 \(streak)" : ""),
                     done: rec.morningDone, open: $open) {
            Button { life.toggleMorning(on: date) } label: { TickCircle(on: rec.morningDone, size: 30) }.buttonStyle(.plain)
        } content: {
            WeekDots(days: days, isDone: { life.day($0).morningDone }, label: "\(count)/7")
            ForEach(steps, id: \.step.id) { item in
                HStack(alignment: .top, spacing: 10) {
                    Text(clock(item.start)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.step.title).font(.footnote)
                        let detail = life.morningDetail(item.step, on: date)
                        if !detail.isEmpty { Text(detail).font(.caption2).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if item.step.optional {
                        Button { life.toggleMorningExtra(item.step.id, on: date) } label: {
                            Image(systemName: "xmark.circle.fill").font(.caption).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                ForEach(life.optionalMorning(notAddedOn: date)) { s in
                    Button { life.toggleMorningExtra(s.id, on: date) } label: {
                        Label("\(s.title) \(s.minutes) د", systemImage: "plus")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(Capsule().strokeBorder(Theme.accent.opacity(0.5)))
                            .foregroundStyle(Theme.accentSoft)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Button("تعديل") { editing = true }.font(.caption2.weight(.semibold)).foregroundStyle(Theme.accentSoft)
            }
        }
        .sheet(isPresented: $editing) { MorningEditor() }
    }
}

struct SocialCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var open = true
    @State private var editing = false

    var body: some View {
        let rec = life.day(date)
        let steps = life.planner.social
        let n = life.socialCount(on: date)
        let days = life.weekDates(date)
        CompactBlock(icon: "video.fill", title: "سوشيال ميديا", subtitle: "\(n) من \(steps.count) اليوم",
                     done: life.socialComplete(on: date), open: $open) {
            ZStack {
                Circle().stroke(Theme.track, lineWidth: 3)
                Circle().trim(from: 0, to: steps.isEmpty ? 0 : CGFloat(n) / CGFloat(steps.count))
                    .stroke(Theme.done, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(n)").font(.caption.bold())
            }
            .frame(width: 30, height: 30)
        } content: {
            WeekDots(days: days, isDone: { life.socialComplete(on: $0) },
                     label: "\(days.filter { life.socialComplete(on: $0) }.count)/7")
            ForEach(steps) { s in
                Button { life.toggleSocial(s.id, on: date) } label: {
                    HStack(spacing: 10) {
                        TickCircle(on: rec.socialDone.contains(s.id), size: 22)
                        Text(s.title).font(.footnote)
                            .strikethrough(rec.socialDone.contains(s.id))
                            .foregroundStyle(rec.socialDone.contains(s.id) ? .secondary : .primary)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            HStack {
                Spacer()
                Button("تعديل الخطوات") { editing = true }.font(.caption2.weight(.semibold)).foregroundStyle(Theme.accentSoft)
            }
        }
        .sheet(isPresented: $editing) { SocialEditor() }
    }
}

struct FoodGymCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var open = true
    @State private var weightText = ""
    @FocusState private var weightFocused: Bool

    var body: some View {
        let rec = life.day(date)
        let gymDay = life.isGymDay(date)
        let gyms = life.gymCount(weekOf: date)
        let outs = life.outsideMeals(weekOf: date)
        let allowed = life.planner.outsideMealsPerWeek
        CompactBlock(icon: "dumbbell.fill", title: "الأكل والجيم",
                     subtitle: "جيم \(gyms)/\(life.planner.gymDays.count) · أكل برا \(outs)/\(allowed) هالأسبوع",
                     done: rec.gymDone, open: $open) {
            Button { life.toggleGym(on: date) } label: { TickCircle(on: rec.gymDone, size: 30) }.buttonStyle(.plain)
        } content: {
            Button { life.toggleGym(on: date) } label: {
                HStack(spacing: 10) {
                    TickCircle(on: rec.gymDone, size: 22)
                    Text(gymDay ? "رحت الجيم اليوم" : "اليوم راحة (إذا رحت علّم)").font(.footnote)
                    Spacer()
                    Text(life.eveningText(LifeStore.weekday(date))).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 10) {
                Button { life.setAteOut(!rec.ateOut, on: date) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: rec.ateOut ? "takeoutbag.and.cup.and.straw.fill" : "takeoutbag.and.cup.and.straw")
                            .foregroundStyle(rec.ateOut ? (outs > allowed && !rec.ateOutExcused ? Theme.danger : Theme.warning) : Color.secondary)
                            .frame(width: 22)
                        Text(rec.ateOut ? "أكلت من برا اليوم" : "ما أكلت من برا").font(.footnote)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                if rec.ateOut {
                    Button { life.setAteOut(true, excused: !rec.ateOutExcused, on: date) } label: {
                        Text(rec.ateOutExcused ? "بعذر ✓" : "بعذر؟")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(rec.ateOutExcused ? Theme.accent.opacity(0.2) : Theme.track))
                    }
                    .buttonStyle(.plain)
                }
            }
            if outs > allowed {
                Text("تعدّيت أكلة برا وحدة هالأسبوع 👀").font(.caption2.bold()).foregroundStyle(Theme.danger)
            }
            HStack(spacing: 10) {
                Image(systemName: "scalemass.fill").foregroundStyle(.secondary).frame(width: 22)
                Text("الوزن").font(.footnote)
                Spacer()
                TextField("—", text: $weightText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.footnote.monospacedDigit())
                    .frame(width: 70)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.cardHigh))
                    .focused($weightFocused)
                Text("كغ").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: loadWeight)
        .onChange(of: date) { old, _ in saveWeight(old); loadWeight() }
        .onChange(of: weightFocused) { _, f in if !f { saveWeight(date) } }
        .onDisappear { saveWeight(date) }
    }

    private func loadWeight() {
        weightText = life.weight(on: date).map { String(format: "%.1f", $0) } ?? ""
    }

    private func saveWeight(_ d: Date) {
        let t = weightText.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "٫", with: ".")
        let v = Double(t)
        if v != life.weight(on: d) { life.setBody(on: d, weight: .some(v)) }
    }
}

// MARK: - The day's execution: 3 priorities with times and notes, plus extra tasks

struct ExecutionCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var plan = ""
    @State private var top = ["", "", ""]
    @State private var notes = ["", "", ""]
    @State private var newTask = ""
    @State private var timeFor: IdentInt?
    @FocusState private var focus: Field?
    enum Field: Hashable { case plan, top(Int), note(Int), task }

    var body: some View {
        PlannerCard(title: "تنفيذ اليوم", icon: "checklist") {
            VStack(alignment: .leading, spacing: 6) {
                Text("خطتي التقريبية").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("شو بدي أعمل اليوم؟ فكرة عامة بس…", text: $plan, axis: .vertical)
                    .lineLimit(2...5)
                    .font(.subheadline)
                    .focused($focus, equals: .plan)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardHigh))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("أهم ٣ أولويات · علّم عليهم بالليل").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
                }
                .padding(.top, 6)
            }
        }
        .onAppear(perform: load)
        .onChange(of: date) { old, _ in commit(old); load() }
        .onChange(of: focus) { _, _ in commit(date) }
        .onDisappear { commit(date) }
        .sheet(item: $timeFor) { t in TimeWindowSheet(index: t.id, date: date) }
    }

    private func load() {
        let rec = life.day(date)
        plan = rec.plan
        top = rec.top3
        notes = rec.top3Notes
    }

    private func commit(_ d: Date) {
        let rec = life.day(d)
        if plan != rec.plan { life.updateDay(d) { $0.plan = plan } }
        for i in 0..<3 {
            if top[i] != rec.top3[i] { life.setTop3(i, top[i], on: d) }
            if notes[i] != rec.top3Notes[i] { life.setTop3Note(i, notes[i], on: d) }
        }
    }

    private func addTask() {
        life.addTask(newTask, minutes: nil, on: date)
        newTask = ""
    }

    private func topRow(_ i: Int) -> some View {
        let rec = life.day(date)
        let done = rec.top3Done[i]
        let empty = top[i].trimmingCharacters(in: .whitespaces).isEmpty
        let hasTime = rec.top3Start[i] >= 0
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button { commit(date); life.toggleTop3(i, on: date) } label: { TickCircle(on: done, size: 28) }
                    .buttonStyle(.plain)
                    .disabled(empty)
                    .opacity(empty ? 0.4 : 1)
                TextField(["أهم شي اليوم", "الثاني", "الثالث"][i], text: $top[i])
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(done)
                    .foregroundStyle(done ? .secondary : .primary)
                    .focused($focus, equals: .top(i))
                    .submitLabel(.done)
                Button { commit(date); timeFor = IdentInt(id: i) } label: {
                    Text(hasTime ? "\(clock(rec.top3Start[i]))–\(clock(rec.top3End[i]))" : "+ وقت")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(hasTime ? Theme.accent.opacity(0.16) : Theme.track))
                        .foregroundStyle(hasTime ? Theme.accentSoft : .secondary)
                }
                .buttonStyle(.plain)
                if !empty && !done {
                    Menu {
                        Button { commit(date); life.postponeTop3(i, from: date); load() } label: {
                            Label("أجّل لبكرا", systemImage: "arrow.uturn.left")
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.caption).foregroundStyle(.secondary).frame(width: 22, height: 28)
                    }
                }
            }
            TextField("ملاحظة…", text: $notes[i], axis: .vertical)
                .lineLimit(1...3)
                .font(.caption)
                .foregroundStyle(.secondary)
                .focused($focus, equals: .note(i))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.cardHigh.opacity(0.7)))
                .padding(.leading, 38)
        }
        .padding(.vertical, 2)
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

/// From–to time for one priority (gets a reminder when it starts).
struct TimeWindowSheet: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let index: Int
    let date: Date
    @State private var start = 9 * 60
    @State private var end = 11 * 60

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    MinuteTimePicker(title: "من", minute: $start)
                    MinuteTimePicker(title: "لـ", minute: $end)
                } footer: { Text("بيجيك تذكير صغير لما يبلش الوقت.") }
                if life.day(date).top3Start[index] >= 0 {
                    Section {
                        Button("شيل الوقت", role: .destructive) {
                            life.setTop3Time(index, start: -1, end: -1, on: date)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(life.day(date).top3[index].isEmpty ? "الوقت" : life.day(date).top3[index])
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.setTop3Time(index, start: start, end: max(end, start + 15), on: date)
                        dismiss()
                    }
                }
            }
            .onAppear {
                let rec = life.day(date)
                if rec.top3Start[index] >= 0 {
                    start = rec.top3Start[index]
                    end = rec.top3End[index]
                } else {
                    // Suggest the hour after the previous priority, or 9:00.
                    let prevEnd = (0..<index).compactMap { rec.top3End[$0] >= 0 ? rec.top3End[$0] : nil }.max()
                    start = prevEnd ?? 9 * 60
                    end = start + 120
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Measuring a project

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
                let history = Array(life.checkIns(goal.id).suffix(5).reversed())
                if !history.isEmpty {
                    Section("آخر القياسات") {
                        ForEach(history) { c in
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
