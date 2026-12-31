import SwiftUI

/// "My Dashboard": horizontal stats, the chosen day's plan, routine timeline and tasks.
/// Picking tomorrow in the date strip is how tomorrow gets planned tonight.
struct DashboardView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var date = Calendar.current.startOfDay(for: Date())
    @State private var editing: Activity?
    @State private var newOneOff = false
    @State private var showStats = false
    @State private var showDayPlan = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    DateStrip(date: $date)
                    summary
                    Top3Card(date: date)
                    if LifeStore.weekday(date) == 7 && Calendar.current.isDateInToday(date)
                        && life.review(for: date).isEmpty {
                        NavigationLink { WeeklyReviewView(saturday: date) } label: {
                            Label("اليوم السبت: خمس دقايق لمراجعة الأسبوع", systemImage: "calendar.badge.clock")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.goals)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.goals.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                    timeline
                    TasksCard(date: date)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("يومي")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { newOneOff = true } label: { Label("نشاط لهاليوم بس", systemImage: "plus") }
                        Button { showDayPlan = true } label: { Label("تعديل خطة هاليوم", systemImage: "slider.horizontal.3") }
                        Button { showStats = true } label: { Label("الوزن والأهداف", systemImage: "scalemass") }
                        NavigationLink { RoutineManagerView() } label: { Label("الروتين الثابت", systemImage: "list.bullet") }
                        NavigationLink { WeekView() } label: { Label("جدول الأسبوع", systemImage: "calendar") }
                    } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(item: $editing) { a in
                ActivityEditor(activity: a, date: date, oneOff: life.isExtra(a, on: date))
            }
            .sheet(isPresented: $newOneOff) {
                ActivityEditor(activity: Activity(title: "", minute: 9 * 60), date: date, oneOff: true, isNew: true)
            }
            .sheet(isPresented: $showStats) { StatsEditor(date: date) }
            .sheet(isPresented: $showDayPlan) { DayPlanEditor(date: date) }
        }
    }

    // MARK: Summary — three numbers only; details live in the other tabs.

    private var summary: some View {
        let weight = life.currentWeight
        let wChange = life.latestAndChange { $0.weight }?.1
        let kcal = life.macros(on: date).kcal
        let c = life.completion(on: date)
        return HStack(spacing: 10) {
            mini("scalemass.fill", Theme.progress, fmt(weight.value), "كغ", weight.logged ? "الوزن" : "الوزن (مبدئي)",
                 change: wChange.map { ($0 > 0 ? "▲ " : "▼ ") + fmt(abs($0)) })
                .onTapGesture { showStats = true }
            mini("flame.fill", Theme.calories, fmt(kcal, 0), "kcal", "من \(fmt(life.data.targets.calories, 0))")
            mini("checkmark.circle.fill", Theme.accent, "\(c.done)/\(c.total)", "", "الروتين")
        }
    }

    private func mini(_ icon: String, _ tint: Color, _ value: String, _ unit: String, _ label: String, change: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon).font(.footnote).foregroundStyle(tint)
                Spacer()
                if let change { Text(change).font(.caption2.monospacedDigit()).foregroundStyle(.secondary) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.title3.weight(.semibold).monospacedDigit())
                if !unit.isEmpty { Text(unit).font(.caption2).foregroundStyle(.secondary) }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
        .contentShape(Rectangle())
    }

    // MARK: Timeline

    private var timeline: some View {
        let items = life.timeline(for: date)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "الروتين")
            if items.isEmpty {
                CardBox { Text("ما في نشاطات لهاليوم. زيد من زر +").foregroundStyle(.secondary) }
            }
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, a in
                    TimelineRow(activity: a, date: date, isLast: i == items.count - 1) { editing = a }
                }
            }
        }
    }
}

/// Seven days from yesterday, scrollable sideways.
struct DateStrip: View {
    @Binding var date: Date
    @EnvironmentObject private var life: LifeStore

    private var days: [Date] {
        let today = Calendar.current.startOfDay(for: Date())
        return (-1...6).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { d in
                    let selected = Calendar.current.isDate(d, inSameDayAs: date)
                    let c = life.completion(on: d)
                    Button { date = d } label: {
                        VStack(spacing: 4) {
                            Text(shortLabel(d)).font(.caption2.weight(.semibold))
                            Text(d.formatted(.dateTime.day().locale(Locale(identifier: "en"))))
                                .font(.headline.monospacedDigit())
                            Circle()
                                .fill(c.total > 0 && c.done == c.total ? Theme.accent : (c.done > 0 ? Theme.accent.opacity(0.4) : .clear))
                                .frame(width: 6, height: 6)
                        }
                        .frame(width: 52, height: 64)
                        .foregroundStyle(selected ? .black : .primary)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? Theme.accent : Theme.card))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? .clear : Theme.hairline))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func shortLabel(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "اليوم" }
        if cal.isDateInTomorrow(d) { return "بكرا" }
        return LifeStore.weekdayName(LifeStore.weekday(d))
    }
}

struct TimelineRow: View {
    @EnvironmentObject private var life: LifeStore
    let activity: Activity
    let date: Date
    let isLast: Bool
    let onEdit: () -> Void

    var body: some View {
        let done = life.isDone(activity, on: date)
        let skipped = life.isSkipped(activity, on: date)
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(activity.timeText)
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(done ? Theme.accent : .secondary)
                    .frame(width: 44)
                Rectangle()
                    .fill(isLast ? Color.clear : Theme.track)
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
                    .padding(.top, 4)
            }

            HStack(spacing: 12) {
                Thumb(file: activity.imageFile, icon: activity.icon, tint: tint, size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(activity.title)
                        .font(.subheadline.weight(.semibold))
                        .strikethrough(skipped)
                        .foregroundStyle(skipped ? .secondary : .primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 4)
                Button { life.toggleDone(activity, on: date) } label: {
                    Image(systemName: done ? "checkmark.circle.fill" : (skipped ? "forward.circle" : "circle"))
                        .font(.title3)
                        .foregroundStyle(done ? Theme.accent : Color.white.opacity(0.25))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.hairline))
            .opacity(skipped ? 0.55 : 1)
            .contentShape(Rectangle())
            .onTapGesture(perform: onEdit)
            .contextMenu {
                Button { life.toggleDone(activity, on: date) } label: { Label(done ? "مش منجز" : "تم", systemImage: "checkmark") }
                Button { life.toggleSkip(activity, on: date) } label: { Label(skipped ? "رجّعه" : "تخطّي اليوم", systemImage: "forward") }
                Button(action: onEdit) { Label("عدّل", systemImage: "pencil") }
                Button(role: .destructive) { life.removeActivity(activity, on: date) } label: {
                    Label("شيله من هاليوم", systemImage: "minus.circle")
                }
            }
            .padding(.bottom, 8)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var tint: Color {
        switch activity.kind {
        case .morningWorkout, .gym: Theme.fitness
        case .meal: Theme.nutrition
        case .weigh: Theme.progress
        case .wake: Theme.calories
        case .normal: Theme.accent
        }
    }

    private var subtitle: String {
        var parts: [String] = ["\(activity.duration) د"]
        switch activity.kind {
        case .morningWorkout:
            let m = life.morningWorkout(for: date)
            if !m.isEmpty { parts.append(m) }
        case .gym:
            if let g = life.gymWorkout(for: date) { parts.append(g.name) }
        case .meal:
            let names = life.plannedMeal(.breakfast, on: date).map(\.name)
            if !names.isEmpty { parts.append(names.joined(separator: "، ")) }
        case .weigh:
            if let w = life.bodyEntry(on: date)?.weight { parts.append("\(fmt(w)) كغ ✓") }
        default:
            break
        }
        if life.isExtra(activity, on: date) { parts.append("لهاليوم بس") }
        if activity.reminder { parts.append("🔔") }
        return parts.joined(separator: " · ")
    }
}

/// The day's three priorities: the core of the daily page. A goal line under them keeps the
/// bigger picture in view.
struct Top3Card: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var texts = ["", "", ""]
    @FocusState private var focused: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "أهم ٣ أولويات")
            CardBox(padding: 14) {
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 10) {
                        let done = life.day(date).top3Done[i]
                        Button { life.toggleTop3(i, on: date) } label: {
                            Text("\(i + 1)")
                                .font(.caption.bold())
                                .frame(width: 24, height: 24)
                                .background(RoundedRectangle(cornerRadius: 7).fill(done ? Theme.goals : Theme.track))
                                .foregroundStyle(done ? Color.black : Color.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(texts[i].trimmingCharacters(in: .whitespaces).isEmpty)
                        TextField(placeholder(i), text: $texts[i])
                            .font(.subheadline)
                            .strikethrough(done)
                            .foregroundStyle(done ? .secondary : .primary)
                            .focused($focused, equals: i)
                            .submitLabel(.done)
                            .onSubmit { commit(i) }
                    }
                    if i < 2 { Divider().overlay(Theme.hairline) }
                }
                if let line = life.focusLine(for: date) {
                    Label(line, systemImage: "scope")
                        .font(.caption)
                        .foregroundStyle(Theme.goals)
                        .lineLimit(2)
                        .padding(.top, 2)
                }
            }
        }
        .onAppear { texts = life.top3(on: date) }
        .onChange(of: date) { old, new in
            for i in 0..<3 where texts[i] != life.top3(on: old)[i] { life.setTop3(i, texts[i], on: old) }
            texts = life.top3(on: new)
        }
        .onChange(of: focused) { old, _ in if let old { commit(old) } }
        .onDisappear { for i in 0..<3 { commit(i) } }
    }

    private func placeholder(_ i: Int) -> String {
        ["أهم شي اليوم", "الثاني", "الثالث"][i]
    }

    private func commit(_ i: Int) {
        if texts[i] != life.top3(on: date)[i] { life.setTop3(i, texts[i], on: date) }
    }
}
