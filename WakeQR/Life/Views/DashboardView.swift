import SwiftUI

/// «يومي»: the paper planner on the phone. Day page, month, quarter and year in one tab —
/// the same order as the notebook: dream for the year → 3 goals a quarter → the month's goals
/// and habits → 3 priorities a day.
struct DashboardView: View {
    @EnvironmentObject private var life: LifeStore
    enum Page: Int, CaseIterable {
        case day, month, quarter, year
        var label: String { ["اليوم", "الشهر", "الربع", "السنة"][rawValue] }
    }
    // A launch argument (-plannerPage N) opens a given page; used by the CI screenshots.
    @State private var page = Page(rawValue: UserDefaults.standard.integer(forKey: "plannerPage")) ?? .day
    @State private var date = Planner.today
    @State private var showReminders = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Picker("الصفحة", selection: $page) {
                        ForEach(Page.allCases, id: \.self) { p in Text(p.label).tag(p) }
                    }
                    .pickerStyle(.segmented)

                    switch page {
                    case .day: DayPage(date: $date)
                    case .month: MonthPage()
                    case .quarter: QuarterPage()
                    case .year: YearPage()
                    }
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
                        NavigationLink { RoutineManagerView() } label: { Label("الروتين الثابت", systemImage: "list.bullet") }
                        NavigationLink { WeekView() } label: { Label("جدول الأسبوع", systemImage: "calendar") }
                        Button { showReminders = true } label: { Label("تذكير الهدف اليومي", systemImage: "bell.badge") }
                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                }
            }
            .sheet(isPresented: $showReminders) { GoalReminderSettings() }
        }
    }
}

// MARK: - Day page

struct DayPage: View {
    @EnvironmentObject private var life: LifeStore
    @Binding var date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            WeekBlockStrip(date: $date)
            DayHeader(date: date)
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
            Top3Card(date: date)
            TasksCard(date: date)
            HourRoutine(date: date)
            NotesCard(date: date)
            Text("«\(FocusQuotes.line(for: date))»")
                .font(.footnote.italic())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
    }
}

/// Seven days at a time, counted from 1 January: 1–7, 8–14, … with arrows for other weeks.
struct WeekBlockStrip: View {
    @Binding var date: Date

    var body: some View {
        let days = Planner.weekDays(date)
        HStack(spacing: 6) {
            arrow("chevron.right", -7)
            ForEach(days, id: \.self) { d in
                let selected = Calendar.current.isDate(d, inSameDayAs: date)
                let today = Calendar.current.isDateInToday(d)
                Button { date = d } label: {
                    VStack(spacing: 3) {
                        Text(["ح", "ن", "ث", "ر", "خ", "ج", "س"][LifeStore.weekday(d) - 1])
                            .font(.caption2.weight(.semibold))
                        Text("\(Calendar.current.component(.day, from: d))")
                            .font(.headline.monospacedDigit())
                        Circle().fill(today && !selected ? Theme.accent : .clear).frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .foregroundStyle(selected ? .black : .primary)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? Theme.accent : Theme.card))
                }
                .buttonStyle(.plain)
            }
            arrow("chevron.left", 7)
        }
    }

    private func arrow(_ icon: String, _ days: Int) -> some View {
        let target = Calendar.current.date(byAdding: .day, value: days, to: Planner.weekDays(date).first ?? date) ?? date
        let allowed = target >= Planner.start || days > 0
        return Button {
            date = max(Planner.start, target)
        } label: {
            Image(systemName: icon).font(.caption.bold()).frame(width: 22, height: 58)
        }
        .buttonStyle(.plain)
        .foregroundStyle(allowed ? Theme.accent : Color.secondary.opacity(0.3))
        .disabled(!allowed)
    }
}

/// "10 · الأحد · يناير 2027 · 2 شعبان 1448 هـ" with quarter, week and day-of-year.
struct DayHeader: View {
    let date: Date

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .monospacedDigit()
            VStack(alignment: .leading, spacing: 3) {
                Text(LifeStore.weekdayName(LifeStore.weekday(date))).font(.title3.bold())
                Text("\(Period.monthName(date)) \(Period.year(date))").font(.subheadline).foregroundStyle(.secondary)
                Text(Planner.hijri(date)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Text("الربع \(Period.quarterNumber(date)) · الأسبوع \(Planner.week(date))")
                    .font(.caption.bold())
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.goals.opacity(0.18)))
                    .foregroundStyle(Theme.goals)
                Text("اليوم \(Planner.dayOfYear(date)) من \(Planner.daysInYear(date))")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// Hours from 6:00 like a paper page. Empty hours have a + to add something; activities can
/// have a reminder (bell). No ticks — it's a plan, not a checklist.
struct HourRoutine: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var editing: Activity?
    @State private var newAt: IdentInt?

    var body: some View {
        let items = life.timeline(for: date)
        let first = min(6, items.map { $0.minute / 60 }.min() ?? 6)
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "الروتين")
            VStack(spacing: 0) {
                ForEach(first...23, id: \.self) { h in
                    let here = items.filter { $0.minute / 60 == h }
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d:00", h))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(here.isEmpty ? .tertiary : .secondary)
                            .frame(width: 44, alignment: .leading)
                            .padding(.top, 11)
                        VStack(spacing: 6) {
                            if here.isEmpty {
                                Button { newAt = IdentInt(id: h * 60) } label: {
                                    HStack {
                                        Spacer()
                                        Image(systemName: "plus").font(.caption2).foregroundStyle(.quaternary)
                                    }
                                    .frame(height: 38)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else {
                                ForEach(here) { a in chip(a) }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, here.isEmpty ? 0 : 6)
                    if h < 23 { Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 68) }
                }
            }
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
        }
        .sheet(item: $editing) { a in
            ActivityEditor(activity: a, date: date, oneOff: life.isExtra(a, on: date))
        }
        .sheet(item: $newAt) { m in
            ActivityEditor(activity: Activity(title: "", minute: m.id, duration: 30), date: date, oneOff: false, isNew: true)
        }
    }

    private func chip(_ a: Activity) -> some View {
        HStack(spacing: 10) {
            Image(systemName: a.icon)
                .font(.footnote)
                .foregroundStyle(Theme.accent)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Theme.accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(a.title).font(.subheadline.weight(.semibold))
                Text(subtitle(a)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 4)
            Button {
                var x = a
                x.reminder.toggle()
                life.saveActivity(x, on: date, oneOff: life.isExtra(a, on: date))
            } label: {
                Image(systemName: a.reminder ? "bell.fill" : "bell.slash")
                    .font(.footnote)
                    .foregroundStyle(a.reminder ? Theme.goals : Color.secondary.opacity(0.5))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.cardHigh))
        .contentShape(Rectangle())
        .onTapGesture { editing = a }
        .contextMenu {
            Button { editing = a } label: { Label("عدّل", systemImage: "pencil") }
            Button(role: .destructive) { life.removeActivity(a, on: date) } label: {
                Label("شيله من هاليوم", systemImage: "minus.circle")
            }
        }
    }

    private func subtitle(_ a: Activity) -> String {
        var parts = ["\(a.timeText) · \(a.duration) د"]
        switch a.kind {
        case .morningWorkout:
            let m = life.morningWorkout(for: date)
            if !m.isEmpty { parts.append(m) }
        case .gym:
            if let g = life.gymWorkout(for: date) { parts.append(g.name) }
        default:
            if !a.details.isEmpty { parts.append(a.details) }
        }
        if life.isExtra(a, on: date) { parts.append("لهاليوم بس") }
        return parts.joined(separator: " · ")
    }
}

/// Free notes for the day, like the right-hand column of the paper page.
struct NotesCard: View {
    @EnvironmentObject private var life: LifeStore
    let date: Date
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "ملاحظات")
            TextField("أي شي بدك تتذكره…", text: $text, axis: .vertical)
                .lineLimit(3...10)
                .font(.subheadline)
                .focused($focused)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
        }
        .onAppear { text = life.day(date).note }
        .onChange(of: date) { old, new in
            if text != life.day(old).note { life.updateDay(old) { $0.note = text } }
            text = life.day(new).note
        }
        .onChange(of: focused) { _, f in if !f { save() } }
        .onDisappear { save() }
    }

    private func save() {
        if text != life.day(date).note { life.updateDay(date) { $0.note = text } }
    }
}

/// Seven days from yesterday, scrollable sideways (used by nutrition).
struct DateStrip: View {
    @Binding var date: Date

    private var days: [Date] {
        let today = Calendar.current.startOfDay(for: Date())
        return (-1...6).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { d in
                    let selected = Calendar.current.isDate(d, inSameDayAs: date)
                    Button { date = d } label: {
                        VStack(spacing: 4) {
                            Text(shortLabel(d)).font(.caption2.weight(.semibold))
                            Text(d.formatted(.dateTime.day().locale(Locale(identifier: "en"))))
                                .font(.headline.monospacedDigit())
                        }
                        .frame(width: 52, height: 58)
                        .foregroundStyle(selected ? .black : .primary)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? Theme.nutrition : Theme.card))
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
