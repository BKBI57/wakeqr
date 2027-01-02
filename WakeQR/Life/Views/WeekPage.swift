import SwiftUI

/// «الأسبوع»: the week at a glance and the Friday review. Weeks run Friday to Thursday.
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
            AreasDashboard(rep: rep, prev: prev, note: $r.areasNote)
            routineChart(days)
            projects(days)
            listCard("أهم الإنجازات", "star.fill", rep.wins.isEmpty ? ["لسا ما في إنجازات معلّمة هالأسبوع."] : Array(rep.wins.prefix(8)),
                     tint: Theme.done)
            socialStats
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

    // MARK: Social media numbers (written by hand every Friday)

    private var socialStats: some View {
        PlannerCard(title: "إحصائيات السوشيال ميديا", icon: "chart.line.uptrend.xyaxis") {
            HStack(spacing: 8) {
                statField("متابعين", $r.socialFollowers)
                statField("مشاهدات", $r.socialViews)
                statField("فيديوهات", $r.socialPosts)
            }
            field("شو زبط وشو لا بالمحتوى", $r.socialNotes)
        }
    }

    private func statField(_ title: String, _ text: Binding<String>) -> some View {
        VStack(spacing: 4) {
            TextField("—", text: text)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.center)
                .font(.headline.monospacedDigit())
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.cardHigh))
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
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

/// The three personal areas in one small dashboard: morning, social media, food and gym.
struct AreasDashboard: View {
    @EnvironmentObject private var life: LifeStore
    let rep: LifeStore.WeekReport
    let prev: LifeStore.WeekReport
    @Binding var note: String

    var body: some View {
        let gymGoal = life.planner.gymDays.count
        let allowed = life.planner.outsideMealsPerWeek
        PlannerCard(title: "حياتي هالأسبوع", icon: "square.grid.2x2.fill") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                cell("روتين الصبح", "sunrise.fill", "\(rep.mornings)/7", rep.mornings - prev.mornings, good: rep.mornings >= 5)
                cell("سوشيال ميديا", "video.fill", "\(rep.socialFullDays)/7", rep.socialFullDays - prev.socialFullDays, good: rep.socialFullDays >= 5)
                cell("الجيم", "dumbbell.fill", "\(rep.gym)/\(gymGoal)", rep.gym - prev.gym, good: rep.gym >= gymGoal)
                cell("أكل من برا", "takeoutbag.and.cup.and.straw.fill", "\(rep.outside)/\(allowed)", prev.outside - rep.outside,
                     good: rep.outside <= allowed)
            }
            if let a = rep.weightFirst, let b = rep.weightLast {
                HStack {
                    Image(systemName: "scalemass.fill").foregroundStyle(.secondary)
                    Text("الوزن").font(.footnote)
                    Spacer()
                    Text(String(format: "%.1f ← %.1f كغ", a, b)).font(.footnote.monospacedDigit())
                    let d = b - a
                    if abs(d) >= 0.05 {
                        Text(String(format: "%+.1f", d)).font(.caption.bold().monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            TextField("ملاحظاتي على الصبح والسوشيال والأكل والجيم…", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .font(.subheadline)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardHigh))
        }
    }

    private func cell(_ title: String, _ icon: String, _ value: String, _ delta: Int, good: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline) {
                Text(value).font(.title3.bold().monospacedDigit()).foregroundStyle(good ? Theme.done : .primary)
                Spacer()
                if delta != 0 {
                    Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
                        .font(.caption2.bold())
                        .foregroundStyle(delta > 0 ? Theme.done : Theme.danger)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.cardHigh))
    }
}

/// The month's count for the three areas, up to today.
struct MonthAreasCard: View {
    @EnvironmentObject private var life: LifeStore
    let month: Date

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let first = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        let all = (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: first) }
        let days = all.filter { $0 <= today }
        let mornings = days.filter { life.day($0).morningDone }.count
        let social = days.filter { life.socialComplete(on: $0) }.count
        let gymDays = days.filter { life.isGymDay($0) }.count
        let gym = days.filter { life.day($0).gymDone }.count
        let outside = days.filter { life.day($0).ateOut && !life.day($0).ateOutExcused }.count
        let weeks = max(1, Int((Double(days.count) / 7).rounded(.up)))
        let weights = days.compactMap { life.weight(on: $0) }
        PlannerCard(title: "حياتي هالشهر", icon: "square.grid.2x2.fill") {
            row("روتين الصبح", "sunrise.fill", mornings, days.count)
            row("سوشيال ميديا (كامل)", "video.fill", social, days.count)
            row("الجيم", "dumbbell.fill", gym, gymDays)
            HStack {
                Label("أكل من برا", systemImage: "takeoutbag.and.cup.and.straw.fill").font(.footnote)
                Spacer()
                let limit = weeks * life.planner.outsideMealsPerWeek
                Text("\(outside) من \(limit) مسموح").font(.footnote.bold().monospacedDigit())
                    .foregroundStyle(outside > limit ? Theme.danger : Theme.done)
            }
            if let a = weights.first, let b = weights.last {
                HStack {
                    Label("الوزن", systemImage: "scalemass.fill").font(.footnote)
                    Spacer()
                    Text(String(format: "%.1f ← %.1f كغ", a, b)).font(.footnote.monospacedDigit())
                }
            }
        }
    }

    private func row(_ title: String, _ icon: String, _ done: Int, _ total: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label(title, systemImage: icon).font(.footnote)
                Spacer()
                Text("\(done)/\(total)").font(.footnote.bold().monospacedDigit())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.done).frame(width: total == 0 ? 0 : geo.size.width * CGFloat(done) / CGFloat(total))
                }
            }
            .frame(height: 6)
        }
    }
}
