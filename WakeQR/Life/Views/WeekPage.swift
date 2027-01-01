import SwiftUI

/// «الأسبوع»: the week at a glance and the Friday review. Weeks are the planner's 7-day blocks.
struct WeekPage: View {
    @EnvironmentObject private var life: LifeStore
    @Binding var date: Date
    @State private var r = WeeklyReview()

    var body: some View {
        let days = life.weekDates(date)
        let rep = life.weekReport(date)
        let prevStart = life.previousWeek(date)
        let prev = life.weekReport(prevStart, upTo: prevStart.addingTimeInterval(6 * 86400))
        VStack(alignment: .leading, spacing: 18) {
            header(days)
            tiles(rep, prev)
            routineChart(days)
            projects(days)
            listCard("أهم الإنجازات", "star.fill", rep.wins.isEmpty ? ["لسا ما في إنجازات معلّمة هالأسبوع."] : Array(rep.wins.prefix(8)),
                     tint: Theme.done)
            unfinished(rep)
            reviewForm
        }
        .onAppear { r = life.review(for: date) }
        .onChange(of: date) { old, new in
            life.setReview(r, for: old)
            r = life.review(for: new)
        }
        .onChange(of: r) { _, new in life.setReview(new, for: date) }
    }

    // MARK: Header

    private func header(_ days: [Date]) -> some View {
        let canGoBack = days[0] > Planner.start
        return HStack {
            Button { move(-7) } label: { Image(systemName: "chevron.right") }
                .disabled(!canGoBack)
                .opacity(canGoBack ? 1 : 0.3)
            Spacer()
            VStack(spacing: 2) {
                Text("الأسبوع \(Planner.week(days[0]))").font(.title2.bold())
                Text("\(LifeStore.shortDate(days[0])) – \(LifeStore.shortDate(days[6])) · المراجعة يوم الجمعة")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { move(7) } label: { Image(systemName: "chevron.left") }
        }
        .font(.headline)
        .foregroundStyle(Theme.accentSoft)
    }

    private func move(_ d: Int) {
        if let x = Calendar.current.date(byAdding: .day, value: d, to: life.weekStart(date)) { date = max(Planner.start, x) }
    }

    // MARK: Numbers vs last week

    private func tiles(_ rep: LifeStore.WeekReport, _ prev: LifeStore.WeekReport) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tile("روتين الصبح", "\(rep.mornings)/\(max(rep.days, 1))", rep.mornings - prev.mornings, "sunrise.fill")
            tile("الأولويات", "\(rep.top3Done)/\(rep.top3Set)", rep.top3Done - prev.top3Done, "3.circle.fill")
            tile("المهام", "\(rep.tasksDone)/\(rep.tasksTotal)", rep.tasksDone - prev.tasksDone, "checklist")
            tile("وقت الإنجاز", durationText(rep.minutesDone), (rep.minutesDone - prev.minutesDone) / 60, "clock.fill", unit: "س")
        }
    }

    private func tile(_ title: String, _ value: String, _ delta: Int, _ icon: String, unit: String = "") -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon).font(.caption).foregroundStyle(Theme.accent)
                Text(title).font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            Text(value).font(.title2.bold().monospacedDigit())
            HStack(spacing: 3) {
                Image(systemName: delta > 0 ? "arrow.up" : (delta < 0 ? "arrow.down" : "equal"))
                Text(delta == 0 ? "زي الأسبوع الماضي" : "\(abs(delta))\(unit) عن الأسبوع الماضي")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(delta > 0 ? Theme.done : (delta < 0 ? Theme.danger : Color.secondary))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.hairline))
    }

    // MARK: Routine commitment, day by day

    private func routineChart(_ days: [Date]) -> some View {
        let today = Calendar.current.startOfDay(for: Date())
        return PlannerCard(title: "الالتزام", icon: "chart.bar.fill") {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days, id: \.self) { d in
                    let p = life.dayProgress(d)
                    let f = d > today || p.total == 0 ? 0 : Double(p.done) / Double(p.total)
                    VStack(spacing: 6) {
                        Circle()
                            .fill(life.day(d).morningDone ? Theme.done : Theme.track)
                            .frame(width: 10, height: 10)
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 6).fill(Theme.track)
                            RoundedRectangle(cornerRadius: 6).fill(Theme.accent).frame(height: max(4, 90 * f))
                        }
                        .frame(height: 90)
                        Text(d > today ? "—" : "\(Int((f * 100).rounded()))٪").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                        Text(["ح", "ن", "ث", "ر", "خ", "ج", "س"][LifeStore.weekday(d) - 1]).font(.caption.bold())
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 14) {
                Label("روتين الصبح", systemImage: "circle.fill").foregroundStyle(Theme.done)
                Label("إنجاز اليوم", systemImage: "square.fill").foregroundStyle(Theme.accent)
            }
            .font(.caption2)
        }
    }

    // MARK: Projects

    private func projects(_ days: [Date]) -> some View {
        let goals = life.goals(in: Period.quarter(days[0]))
        let before = days[0].addingTimeInterval(-86400)
        return PlannerCard(title: "تطور المشاريع", icon: "flag.checkered") {
            if goals.isEmpty {
                Text("مشاريعك هي أهداف الربع. حطها من صفحة «الربع».").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(goals) { g in
                let now = life.projectPercent(g, on: days[6])
                let delta = now - life.projectPercent(g, on: before)
                let k0 = LifeStore.key(days[0]), k6 = LifeStore.key(days[6])
                let count = life.checkIns(g.id).filter { $0.day >= k0 && $0.day <= k6 }.count
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(g.title).font(.subheadline.weight(.medium)).lineLimit(1)
                        Spacer()
                        Text("\(now)٪").font(.subheadline.bold().monospacedDigit())
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.track)
                            Capsule().fill(Theme.accent).frame(width: geo.size.width * CGFloat(now) / 100)
                        }
                    }
                    .frame(height: 6)
                    HStack {
                        Text(delta == 0 ? "ما تحرك هالأسبوع" : "\(delta > 0 ? "+" : "")\(delta)٪ هالأسبوع")
                            .foregroundStyle(delta > 0 ? Theme.done : (delta < 0 ? Theme.danger : Color.secondary))
                        Spacer()
                        Text("قست \(count) مرات").foregroundStyle(.secondary)
                    }
                    .font(.caption2.weight(.semibold))
                }
            }
        }
    }

    // MARK: Lists

    private func listCard(_ title: String, _ icon: String, _ items: [String], tint: Color) -> some View {
        PlannerCard(title: title, icon: icon) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, t in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(tint).frame(width: 6, height: 6).padding(.top, 7)
                    Text(t).font(.subheadline)
                }
            }
        }
    }

    private func unfinished(_ rep: LifeStore.WeekReport) -> some View {
        PlannerCard(title: "ما خلص", icon: "tray.full") {
            if rep.unfinished.isEmpty {
                Text("كلشي خلص 👏").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Array(rep.unfinished.prefix(10).enumerated()), id: \.offset) { _, u in
                HStack {
                    Text(u.title).font(.subheadline)
                    Spacer()
                    if u.postponed > 0 {
                        Text("تأجلت \(u.postponed)").font(.caption2.bold())
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(Theme.warning.opacity(0.18))).foregroundStyle(Theme.warning)
                    }
                }
            }
        }
    }

    // MARK: The review itself

    private var reviewForm: some View {
        PlannerCard(title: "مراجعتي", icon: "pencil.line") {
            VStack(alignment: .leading, spacing: 6) {
                Text("تقييمي للأسبوع").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(1...10, id: \.self) { n in
                        Button { r.score = n } label: {
                            Text("\(n)").font(.caption.bold().monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(RoundedRectangle(cornerRadius: 8).fill(r.score == n ? Theme.accent : Theme.cardHigh))
                                .foregroundStyle(r.score == n ? Color.black : Color.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            field("أهم شي أنجزته", $r.wins)
            field("شو ما زبط وليش", $r.missed)
            field("أهم تحسين للأسبوع الجاي", $r.nextFocus)
            Text("التحسين بيطلعلك كل يوم بالأسبوع الجاي.").font(.caption2).foregroundStyle(.secondary)
            ShareLink(item: life.weekSummaryText(date)) {
                Label("ابعت الأسبوع كنص (لصاحبك أو لـ Claude)", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.accent.opacity(0.16)))
                    .foregroundStyle(Theme.accentSoft)
            }
        }
    }

    private func field(_ title: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            TextField("…", text: text, axis: .vertical)
                .lineLimit(1...5)
                .font(.subheadline)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardHigh))
        }
    }
}
