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
                VStack(alignment: .leading, spacing: 18) {
                    DateStrip(date: $date)
                    statsRow
                    dayFocus
                    timeline
                    TasksCard(date: date)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("يومي")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { newOneOff = true } label: { Label("نشاط لهاليوم بس", systemImage: "plus") }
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

    // MARK: Stats

    private var statsRow: some View {
        let t = life.data.targets
        let weight = life.currentWeight
        let wChange = life.latestAndChange { $0.weight }?.1
        let waist = life.latestAndChange { $0.waist }
        let steps = life.bodyEntry(on: date)?.steps
        let m = life.macros(on: date)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                StatCard(icon: "scalemass.fill", value: fmt(weight.value), unit: "كغ", label: "الوزن",
                         change: wChange, note: weight.logged ? nil : "مبدئي")
                StatCard(icon: "ruler.fill", value: fmt(t.heightCm, 0), unit: "سم", label: "الطول", tint: .cyan)
                StatCard(icon: "flame.fill", value: fmt(m.kcal, 0), unit: "/ \(fmt(t.calories, 0))", label: "سعرات", tint: .orange)
                StatCard(icon: "bolt.heart.fill", value: fmt(m.protein, 0), unit: "/ \(fmt(t.protein, 0)) غ", label: "بروتين", tint: Theme.protein)
                StatCard(icon: "leaf.fill", value: fmt(m.carbs, 0), unit: "/ \(fmt(t.carbs, 0)) غ", label: "كربوهيدرات", tint: Theme.carbs)
                StatCard(icon: "drop.fill", value: fmt(m.fat, 0), unit: "/ \(fmt(t.fat, 0)) غ", label: "دهون", tint: Theme.fat)
                StatCard(icon: "figure.walk", value: steps.map { "\($0)" } ?? "—", unit: "خطوة", label: "خطوات / \(t.steps)", tint: .green)
                StatCard(icon: "circle.dashed", value: waist.map { fmt($0.0) } ?? "—", unit: "سم", label: "الخصر",
                         tint: .pink, change: waist?.1, upIsGood: false)
            }
            .padding(.vertical, 2)
        }
        .onTapGesture { showStats = true }
    }

    // MARK: Day focus

    private var dayFocus: some View {
        let morning = life.morningWorkout(for: date)
        let gym = life.gymWorkout(for: date)
        let plan = life.weekPlan(LifeStore.weekday(date))
        let (done, total) = life.completion(on: date)
        return CardBox {
            HStack {
                Text("خطة \(life.dayLabel(date))").font(.headline)
                Spacer()
                Text("\(done)/\(total) ✓").font(.subheadline.bold().monospacedDigit()).foregroundStyle(Theme.accent)
                Button("عدّل") { showDayPlan = true }.font(.subheadline)
            }
            focusRow("figure.run", Theme.fitness, "تمرين الصبح", morning.isEmpty ? "ما في" : morning)
            if let gym {
                NavigationLink {
                    WorkoutSessionView(workout: gym, date: date)
                } label: {
                    focusRow("dumbbell.fill", Theme.fitness, "الجيم", "\(gym.name) · \(gym.exercises.count) تمارين", chevron: true)
                }
                .buttonStyle(.plain)
            } else {
                focusRow("bed.double.fill", .secondary, "الجيم", "راحة")
            }
            if !plan.recovery.isEmpty { focusRow("heart.fill", .pink, "استشفاء", plan.recovery) }
            if !plan.nutrition.isEmpty { focusRow("fork.knife", Theme.nutrition, "أكل", plan.nutrition) }
            if !plan.priorities.isEmpty { focusRow("star.fill", .yellow, "أولويات", plan.priorities) }
        }
    }

    private func focusRow(_ icon: String, _ tint: Color, _ title: String, _ value: String, chevron: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint).frame(width: 22)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).multilineTextAlignment(.trailing)
            if chevron { Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary) }
        }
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
                    let (done, total) = life.completion(on: d)
                    Button { date = d } label: {
                        VStack(spacing: 4) {
                            Text(shortLabel(d)).font(.caption.bold())
                            Text(d.formatted(.dateTime.day().locale(Locale(identifier: "en"))))
                                .font(.title3.bold().monospacedDigit())
                            Circle()
                                .fill(total > 0 && done == total ? Theme.accent : (done > 0 ? Theme.accent.opacity(0.4) : .clear))
                                .frame(width: 6, height: 6)
                        }
                        .frame(width: 58, height: 72)
                        .foregroundStyle(selected ? .black : .primary)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? Theme.accent : Theme.card))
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
                    .fill(isLast ? Color.clear : Color(white: 0.22))
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
                    .padding(.top, 4)
            }

            HStack(spacing: 12) {
                Thumb(file: activity.imageFile, icon: activity.icon, tint: tint, size: 42)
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
                        .font(.title2)
                        .foregroundStyle(done ? Theme.accent : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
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
        case .wake: .orange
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
        case .weigh:
            if let w = life.bodyEntry(on: date)?.weight { parts.append("\(fmt(w)) كغ ✓") }
        default:
            break
        }
        if !activity.details.isEmpty && activity.kind == .normal { parts.append(activity.details) }
        if life.isExtra(activity, on: date) { parts.append("لهاليوم بس") }
        if activity.reminder { parts.append("🔔") }
        return parts.joined(separator: " · ")
    }
}
