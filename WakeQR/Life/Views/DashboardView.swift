import SwiftUI

/// «يومي»: three layers in one tab. Day (morning routine + the day's execution + the rest of
/// the day), week (review every Friday), and the month, quarter and year pages of the planner.
struct DashboardView: View {
    @EnvironmentObject private var life: LifeStore
    enum Page: Int, CaseIterable {
        case day, week, month, quarter, year
        var label: String { ["اليوم", "الأسبوع", "الشهر", "الربع", "السنة"][rawValue] }
    }
    // A launch argument (-plannerPage N) opens a given page; used by the CI screenshots.
    @State private var page = Page(rawValue: UserDefaults.standard.integer(forKey: "plannerPage")) ?? .day
    @State private var date = Planner.today
    @State private var weekDate = Planner.today

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Picker("الصفحة", selection: $page) {
                            ForEach(Page.allCases, id: \.self) { p in Text(p.label).tag(p) }
                        }
                        .pickerStyle(.segmented)

                        switch page {
                        case .day: DayPage(date: $date, openReview: openReview)
                        case .week: WeekPage(date: $weekDate)
                        case .month: MonthPage()
                        case .quarter: QuarterPage()
                        case .year: YearPage()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 32)
                }
                .onAppear {
                    // CI screenshots: -dayAnchor execution|periods scrolls the day page.
                    if let anchor = UserDefaults.standard.string(forKey: "dayAnchor") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo(anchor, anchor: .top) }
                    }
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("يومي")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        NavigationLink { PlannerSettingsView() } label: { Label("إعدادات يومي والمنبهات", systemImage: "gearshape") }
                        NavigationLink { WeekPlanEditor() } label: { Label("جدول الأسبوع", systemImage: "calendar") }
                        NavigationLink { RoutineManagerView() } label: { Label("منبهات إضافية", systemImage: "bell") }
                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                }
            }
        }
    }

    /// Friday: review the week that just ended (the day before today's block).
    private func openReview() {
        weekDate = max(Planner.start, Calendar.current.date(byAdding: .day, value: -1, to: life.weekStart(Date())) ?? Date())
        page = .week
    }
}

// MARK: - Day page

struct DayPage: View {
    @EnvironmentObject private var life: LifeStore
    @Binding var date: Date
    var openReview: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            WeekBlockStrip(date: $date)
            TodayHeader(date: date)
            if life.needsUniAnswer(date) { UniQuestionCard(date: date) }
            if let better = life.improvement(for: date) {
                Label("تحسين هالأسبوع: \(better)", systemImage: "arrow.up.right.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accentSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.accent.opacity(0.10)))
            }
            if reviewDue {
                Button(action: openReview) {
                    Label("اليوم الجمعة: خمس دقايق لمراجعة الأسبوع", systemImage: "calendar.badge.clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accentSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.accent.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }
            MorningCard(date: date)
            ExecutionCard(date: date).id("execution")
            PeriodsCard(date: date).id("periods")
            ProjectsCard(date: date)
            NotesCard(date: date)
            Text("«\(FocusQuotes.line(for: date))»")
                .font(.footnote.italic())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
    }

    private var reviewDue: Bool {
        guard Calendar.current.isDateInToday(date), LifeStore.weekday(date) == 6 else { return false }
        let lastWeek = Calendar.current.date(byAdding: .day, value: -1, to: life.weekStart(date)) ?? date
        return lastWeek >= Planner.start && life.review(for: lastWeek).isEmpty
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

