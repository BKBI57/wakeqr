import SwiftUI
import Charts

/// Trends, not single days: weight with a 7-day average, waist, steps, nutrition and routine
/// consistency, and gym progress per exercise.
struct ProgressTabView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var range = 30
    @State private var logToday = false

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private func daysBack(_ n: Int) -> [Date] {
        (0..<n).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: today) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    reviewCard
                    Button { logToday = true } label: {
                        Label("سجّل وزن اليوم والقياسات", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.progress.opacity(0.16)))
                            .foregroundStyle(Theme.progress)
                    }
                    .buttonStyle(.plain)
                    Picker("المدة", selection: $range) {
                        Text("أسبوعين").tag(14)
                        Text("شهر").tag(30)
                        Text("٣ شهور").tag(90)
                    }
                    .pickerStyle(.segmented)

                    summaryRow
                    weightCard
                    waistCard
                    stepsCard
                    nutritionCard
                    gymCard

                    NavigationLink { BodyHistoryView() } label: {
                        CardBox {
                            HStack {
                                Image(systemName: "list.bullet.rectangle").foregroundStyle(Theme.progress)
                                Text("كل القياسات (تعديل وتصحيح)")
                                Spacer()
                                Image(systemName: "chevron.left").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("التقدّم")
            .sheet(isPresented: $logToday) { StatsEditor(date: today) }
        }
    }

    /// The weekly review lives here: every Saturday evening a reminder with its own tone.
    private var reviewCard: some View {
        let sat = LifeStore.saturday(endingWeekOf: today)
        let r = life.review(for: sat)
        let st = life.weekStats(endingOn: sat)
        return NavigationLink { WeeklyReviewView(saturday: sat) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("مراجعة الأسبوع", systemImage: r.isEmpty ? "calendar.badge.clock" : "checkmark.seal.fill")
                        .font(.headline)
                    Spacer()
                    Text(r.isEmpty ? "كل سبت ٨:٣٠" : "تمّت ✓").font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.25)))
                }
                HStack(spacing: 10) {
                    pill("\(st.top3Done)/\(st.top3Set)", "أولويات")
                    pill("\(st.tasksDone)", "مهام")
                    pill("\(st.habitTicks)/\(st.habitSlots)", "عادات")
                    pill(r.score > 0 ? "\(r.score)/10" : "—", "تقييمي")
                }
                Text("٥ دقايق: شو أنجزت، شو فاتك وليش، وشو بتغيّر الأسبوع الجاي.")
                    .font(.caption).opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.progress.opacity(0.85), Color(hex: 0x5B5FC7)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
        }
        .buttonStyle(.plain)
    }

    private func pill(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline.monospacedDigit())
            Text(label).font(.caption2).opacity(0.85)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.14)))
    }

    private var bodyInRange: [BodyEntry] {
        let start = LifeStore.key(Calendar.current.date(byAdding: .day, value: -(range - 1), to: today) ?? today)
        return life.sortedBody.filter { $0.day >= start }
    }

    private var summaryRow: some View {
        let avg = life.weeklyAverage(endingAt: today)
        let prevAvg = life.weeklyAverage(endingAt: Calendar.current.date(byAdding: .day, value: -7, to: today) ?? today)
        let monthAgo = life.weeklyAverage(endingAt: Calendar.current.date(byAdding: .day, value: -30, to: today) ?? today)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                StatCard(icon: "scalemass.fill", value: fmt(life.currentWeight.value), unit: "كغ", label: "آخر وزن", tint: Theme.progress)
                StatCard(icon: "chart.line.flattrend.xyaxis", value: avg.map { fmt($0) } ?? "—", unit: "كغ", label: "معدل ٧ أيام",
                         tint: Theme.progress, change: avg.flatMap { a in prevAvg.map { a - $0 } })
                StatCard(icon: "calendar", value: (avg.flatMap { a in monthAgo.map { (a - $0 >= 0 ? "+" : "") + fmt(a - $0) } }) ?? "—",
                         unit: "كغ", label: "تغيّر الشهر", tint: Theme.progress)
            }
        }
    }

    // MARK: Charts

    private struct DayValue: Identifiable { var id: Date { date }; let date: Date; let value: Double }
    private struct Point: Identifiable { let id = UUID(); let date: Date; let value: Double; let series: String }

    private var weightCard: some View {
        let entries = bodyInRange.filter { $0.weight != nil }
        var points = entries.map { Point(date: LifeStore.date($0.day), value: $0.weight!, series: "الوزن") }
        for e in entries {
            let d = LifeStore.date(e.day)
            if let a = life.weeklyAverage(endingAt: d) { points.append(Point(date: d, value: a, series: "معدل ٧ أيام")) }
        }
        return CardBox {
            Label("الوزن", systemImage: "scalemass.fill").font(.headline).foregroundStyle(Theme.progress)
            if entries.count < 2 {
                empty("سجّل وزنك كل صبح (بعد الحمام وقبل الفطور) لتطلع الخطوط هون.")
            } else {
                Chart(points) { p in
                    LineMark(x: .value("اليوم", p.date), y: .value("كغ", p.value))
                        .foregroundStyle(by: .value("", p.series))
                        .interpolationMethod(.catmullRom)
                    if p.series == "الوزن" {
                        PointMark(x: .value("اليوم", p.date), y: .value("كغ", p.value))
                            .foregroundStyle(by: .value("", p.series))
                            .symbolSize(18)
                    }
                }
                .chartForegroundStyleScale(["الوزن": Theme.progress.opacity(0.55), "معدل ٧ أيام": Color.white.opacity(0.9)])
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 200)
                .environment(\.layoutDirection, .leftToRight)   // time runs left → right
            }
        }
    }

    private var waistCard: some View {
        let entries = bodyInRange.filter { $0.waist != nil }
        return CardBox {
            Label("الخصر (أسبوعيًا)", systemImage: "circle.dashed").font(.headline).foregroundStyle(Theme.waist)
            if entries.count < 2 {
                empty("قيس خصرك مرة بالأسبوع على مستوى السرّة.")
            } else {
                Chart(entries) { e in
                    LineMark(x: .value("اليوم", LifeStore.date(e.day)), y: .value("سم", e.waist!)).foregroundStyle(Theme.waist)
                    PointMark(x: .value("اليوم", LifeStore.date(e.day)), y: .value("سم", e.waist!)).foregroundStyle(Theme.waist)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 150)
                .environment(\.layoutDirection, .leftToRight)   // time runs left → right
            }
        }
    }

    private var stepsCard: some View {
        let days = daysBack(min(range, 30))
        let data = days.map { d in DayValue(date: d, value: Double(life.bodyEntry(on: d)?.steps ?? 0)) }
        let logged = data.filter { $0.value > 0 }
        return CardBox {
            HStack {
                Label("الخطوات", systemImage: "figure.walk").font(.headline).foregroundStyle(Theme.nutrition)
                Spacer()
                if !logged.isEmpty {
                    Text("معدل \(Int(logged.map(\.value).reduce(0, +)) / logged.count)").font(.caption).foregroundStyle(.secondary)
                }
            }
            if logged.isEmpty {
                empty("اكتب خطواتك من تطبيق الصحة بنهاية اليوم (من الأرقام بالصفحة الرئيسية).")
            } else {
                Chart {
                    ForEach(data) { p in
                        BarMark(x: .value("اليوم", p.date, unit: .day), y: .value("خطوات", p.value))
                            .foregroundStyle(p.value >= Double(life.data.targets.steps) ? Theme.steps : Theme.steps.opacity(0.4))
                    }
                    RuleMark(y: .value("الهدف", life.data.targets.steps))
                        .foregroundStyle(Color.white.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                }
                .frame(height: 150)
                .environment(\.layoutDirection, .leftToRight)   // time runs left → right
            }
        }
    }

    private var nutritionCard: some View {
        let days = daysBack(min(range, 30))
        let data = days.map { d in DayValue(date: d, value: life.macros(on: d).kcal) }
        let proteins = days.map { life.macros(on: $0) }.filter { $0.kcal > 0 }.map(\.protein)
        let c = life.nutritionConsistency(lastDays: min(range, 30))
        let target = life.data.targets.calories
        return CardBox {
            HStack {
                Label("الالتزام بالأكل", systemImage: "fork.knife").font(.headline).foregroundStyle(Theme.nutrition)
                Spacer()
                Text(c.logged == 0 ? "—" : "\(c.hit)/\(c.logged) يوم ضمن ±١٠٪")
                    .font(.caption.bold()).foregroundStyle(.secondary)
            }
            if data.allSatisfy({ $0.value == 0 }) {
                empty("سجّل وجباتك بصفحة التغذية.")
            } else {
                Chart {
                    ForEach(data) { p in
                        BarMark(x: .value("اليوم", p.date, unit: .day), y: .value("kcal", p.value))
                            .foregroundStyle(abs(p.value - target) <= target * 0.1 ? Theme.nutrition : Theme.warning.opacity(0.6))
                    }
                    RuleMark(y: .value("الهدف", target))
                        .foregroundStyle(Color.white.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                }
                .frame(height: 150)
                .environment(\.layoutDirection, .leftToRight)   // time runs left → right
                if !proteins.isEmpty {
                    let avgP = proteins.reduce(0, +) / Double(proteins.count)
                    Text("معدل البروتين: \(fmt(avgP, 0)) / \(fmt(life.data.targets.protein, 0)) غ باليوم")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var routineCard: some View {
        let days = daysBack(14)
        let data = days.map { d -> DayValue in
            let c = life.completion(on: d)
            return DayValue(date: d, value: c.total == 0 ? 0 : Double(c.done) / Double(c.total) * 100)
        }
        return CardBox {
            Label("إنجاز الروتين (آخر ١٤ يوم)", systemImage: "checklist").font(.headline).foregroundStyle(Theme.accent)
            Chart(data) { p in
                BarMark(x: .value("اليوم", p.date, unit: .day), y: .value("٪", p.value)).foregroundStyle(Theme.accent)
            }
            .chartYScale(domain: 0...100)
            .frame(height: 120)
            .environment(\.layoutDirection, .leftToRight)   // time runs left → right
        }
    }

    private var gymCard: some View {
        let all = life.data.workouts.flatMap { $0.exercises }
        let tracked = all.filter { !life.logs(for: $0.id).isEmpty }
        return CardBox {
            Label("أداء الجيم", systemImage: "dumbbell.fill").font(.headline).foregroundStyle(Theme.fitness)
            if tracked.isEmpty {
                empty("سجّل أوزانك بالجيم من صفحة اللياقة.")
            }
            ForEach(tracked) { e in
                let logs = life.logs(for: e.id)
                let first = logs.first!.topWeight, last = logs.last!.topWeight
                NavigationLink { ExerciseLogView(exerciseID: e.id, date: today) } label: {
                    HStack {
                        Text(e.name).font(.subheadline)
                        Spacer()
                        Text("\(fmt(last)) كغ").font(.subheadline.bold().monospacedDigit())
                        Text("\(last - first >= 0 ? "+" : "")\(fmt(last - first))")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(last > first ? Theme.nutrition : .secondary)
                        Text("· \(logs.count) جلسات").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Every measurement, newest first: edit, correct, delete, or add a past one.
struct BodyHistoryView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editingDate: Date?

    var body: some View {
        List {
            ForEach(Array(life.sortedBody.reversed())) { e in
                Button { editingDate = LifeStore.date(e.day) } label: {
                    HStack {
                        Text(life.dayLabel(LifeStore.date(e.day))).font(.subheadline)
                        Spacer()
                        if let w = e.weight { Text("\(fmt(w)) كغ").monospacedDigit() }
                        if let w = e.waist { Text("· خصر \(fmt(w))").foregroundStyle(.secondary) }
                        if let s = e.steps { Text("· \(s) خطوة").foregroundStyle(.secondary) }
                    }
                    .font(.subheadline)
                }
                .buttonStyle(.plain)
            }
            .onDelete { idx in
                let list = Array(life.sortedBody.reversed())
                for i in idx { life.deleteBody(list[i]) }
            }
            if life.data.body.isEmpty { Text("لسا ما في قياسات.").foregroundStyle(.secondary) }
        }
        .navigationTitle("القياسات")
        .toolbar {
            Button { editingDate = Calendar.current.startOfDay(for: Date()) } label: { Image(systemName: "plus") }
        }
        .sheet(item: Binding(get: { editingDate.map { IdentDate(id: $0) } }, set: { editingDate = $0?.id })) { d in
            PastEntryEditor(date: d.id)
        }
    }
}

struct IdentDate: Identifiable { let id: Date }

private struct PastEntryEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State var date: Date
    @State private var weight = 0.0
    @State private var waist = 0.0
    @State private var steps = 0

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("اليوم", selection: $date, in: ...Date(), displayedComponents: .date)
                    .onChange(of: date) { _, _ in load() }
                NumberField(title: "الوزن", value: $weight, unit: "كغ")
                NumberField(title: "الخصر", value: $waist, unit: "سم")
                IntField(title: "الخطوات", value: $steps)
            }
            .navigationTitle("قياس")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        life.setBody(on: date, weight: .some(weight > 0 ? weight : nil),
                                     waist: .some(waist > 0 ? waist : nil), steps: .some(steps > 0 ? steps : nil))
                        dismiss()
                    }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        let e = life.bodyEntry(on: date)
        weight = e?.weight ?? 0
        waist = e?.waist ?? 0
        steps = e?.steps ?? 0
    }
}
