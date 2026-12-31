import SwiftUI

/// Daily nutrition: macro bars, five meals, water, supplements, templates, preferences.
struct NutritionView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var date = Calendar.current.startOfDay(for: Date())
    @State private var adding: MealSlot?
    @State private var editingFood: (slot: MealSlot, item: FoodItem)?
    @State private var templateFor: MealSlot?
    @State private var templateName = ""
    @State private var copyFailed = false

    var body: some View {
        let t = life.data.targets
        let m = life.macros(on: date)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    DateStrip(date: $date)

                    CardBox {
                        MacroBar(label: "السعرات", value: m.kcal, target: t.calories, unit: "kcal", tint: Theme.calories)
                        MacroBar(label: "البروتين", value: m.protein, target: t.protein, unit: "غ", tint: Theme.protein)
                        MacroBar(label: "الكربوهيدرات", value: m.carbs, target: t.carbs, unit: "غ", tint: Theme.carbs)
                        MacroBar(label: "الدهون", value: m.fat, target: t.fat, unit: "غ", tint: Theme.fat)
                    }

                    if !life.foodsMissingValues.isEmpty {
                        NavigationLink { FoodLibraryView() } label: {
                            Label("\(life.foodsMissingValues.count) أكلات بالخطة لسا بدون قيم — عبّيها من الملصق مرة وحدة",
                                  systemImage: "info.circle")
                                .font(.footnote)
                                .foregroundStyle(Theme.warning)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }

                    waterCard
                    supplementsRow

                    ForEach(life.visibleSlots()) { slot in mealCard(slot) }

                    NavigationLink { FoodPreferencesView() } label: {
                        CardBox {
                            HStack {
                                Image(systemName: "heart.text.square.fill").foregroundStyle(Theme.nutrition)
                                Text("الأكل اللي بحبه واللي ما بحبه")
                                Spacer()
                                Image(systemName: "chevron.left").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("التغذية")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        NavigationLink { MealPlanView() } label: { Label("خطة الأكل للأسبوع", systemImage: "calendar") }
                        NavigationLink { FoodLibraryView() } label: { Label("أكلاتي المحفوظة", systemImage: "books.vertical") }
                        NavigationLink { TemplatesView() } label: { Label("قوالب الوجبات", systemImage: "square.stack") }
                        Toggle("دمج سناك ١ مع الفطور", isOn: $life.data.mergeSnackWithBreakfast)
                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                }
            }
            .sheet(item: $adding) { slot in AddFoodSheet(slot: slot, date: date) }
            .sheet(isPresented: Binding(get: { editingFood != nil }, set: { if !$0 { editingFood = nil } })) {
                if let e = editingFood {
                    FoodEditor(food: e.item, title: "تعديل") { updated in
                        var items = life.meal(e.slot, on: date)
                        if let i = items.firstIndex(where: { $0.id == updated.id }) { items[i] = updated }
                        life.setMeal(e.slot, on: date, items)
                    }
                }
            }
            .alert("احفظ الوجبة كقالب", isPresented: Binding(get: { templateFor != nil }, set: { if !$0 { templateFor = nil } })) {
                TextField("اسم القالب", text: $templateName)
                Button("حفظ") {
                    if let slot = templateFor {
                        life.saveTemplate(name: templateName.isEmpty ? slot.label : templateName, items: life.meal(slot, on: date))
                    }
                    templateName = ""
                }
                Button("إلغاء", role: .cancel) { templateName = "" }
            }
            .alert("ما لقيت هاي الوجبة بيوم قبل", isPresented: $copyFailed) { Button("تمام") {} }
        }
    }

    /// One tap a day instead of counting glasses.
    private var waterCard: some View {
        let done = life.day(date).water > 0
        return Button {
            life.updateDay(date) { $0.water = done ? 0 : 1 }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "drop.fill" : "drop")
                    .font(.title3)
                    .foregroundStyle(Theme.water)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.water.opacity(0.14)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("شربت مي كفاية اليوم؟").font(.subheadline.weight(.semibold))
                    Text(done ? "تمام ✓" : "علّم مرة وحدة بآخر اليوم").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(done ? Theme.water : Color.secondary.opacity(0.5))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
        }
        .buttonStyle(.plain)
    }

    /// One-tap adds for the supplements in the food library.
    private var supplementsRow: some View {
        let sup = life.data.foodLibrary.filter { $0.name.contains("Whey") || $0.name.contains("كرياتين") || $0.name.localizedCaseInsensitiveContains("creatine") }
        return Group {
            if !sup.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(sup) { f in
                            let taken = life.day(date).meals.values.flatMap { $0 }.contains { $0.name == f.name }
                            Button {
                                life.addFood(f, to: .snack2, on: date)
                            } label: {
                                Label(f.name, systemImage: taken ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .background(Capsule().fill(taken ? Theme.nutrition.opacity(0.25) : Theme.card))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func mealCard(_ slot: MealSlot) -> some View {
        let items = life.meal(slot, on: date)
        let mm = Macros.of(items)
        let title = slot == .breakfast && life.data.mergeSnackWithBreakfast ? "الفطور + سناك" : slot.label
        return CardBox {
            HStack {
                Image(systemName: slot.icon).foregroundStyle(Theme.nutrition)
                Text(title).font(.headline)
                Spacer()
                Text("بروتين \(fmt(mm.protein, 0)) غ · \(fmt(mm.kcal, 0)) kcal")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Menu {
                    Button { adding = slot } label: { Label("زيد أكلة", systemImage: "plus") }
                    Button { if !life.copyPreviousMeal(slot, to: date) { copyFailed = true } } label: {
                        Label("انسخ من آخر يوم", systemImage: "doc.on.doc")
                    }
                    if !items.isEmpty {
                        Button { templateFor = slot } label: { Label("احفظها قالب", systemImage: "square.and.arrow.down") }
                        Button(role: .destructive) { life.setMeal(slot, on: date, []) } label: { Label("فضّي الوجبة", systemImage: "trash") }
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.title3) }
            }
            ForEach(items) { f in
                HStack(spacing: 10) {
                    Thumb(file: f.imageFile, icon: "fork.knife", tint: Theme.nutrition, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(f.name).font(.subheadline.weight(.semibold))
                        Text("\(fmt(f.grams, 0)) غ · \(fmt(f.kcal, 0)) kcal · بروتين \(fmt(f.protein, 0)) غ")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let bad = life.dislikedMatch(f.name) {
                        Image(systemName: "hand.thumbsdown.fill").foregroundStyle(Theme.warning).help(bad)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { editingFood = (slot, f) }
                .contextMenu {
                    Button { editingFood = (slot, f) } label: { Label("عدّل", systemImage: "pencil") }
                    Button { life.saveToLibrary(f) } label: { Label("احفظها بأكلاتي", systemImage: "books.vertical") }
                    Button(role: .destructive) {
                        life.setMeal(slot, on: date, items.filter { $0.id != f.id })
                    } label: { Label("احذف", systemImage: "trash") }
                }
            }
            if items.isEmpty {
                let planned = life.plannedMeal(slot, on: date)
                if planned.isEmpty {
                    Button { adding = slot } label: {
                        Label("زيد أكل", systemImage: "plus").font(.subheadline)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("الخطة").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        ForEach(planned) { f in
                            HStack {
                                Text(f.name).font(.subheadline)
                                Spacer()
                                Text("\(fmt(f.grams, 0)) غ").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .foregroundStyle(.secondary)
                        }
                        HStack {
                            Button { life.logPlannedMeal(slot, on: date) } label: {
                                Label("أكلتها", systemImage: "checkmark")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Capsule().fill(Theme.nutrition.opacity(0.18)))
                                    .foregroundStyle(Theme.nutrition)
                            }
                            .buttonStyle(.plain)
                            Button { adding = slot } label: { Text("أكلت شي تاني").font(.subheadline) }
                        }
                        .padding(.top, 2)
                    }
                }
            }
        }
    }
}

/// Pick from saved foods or templates, or type a new one.
struct AddFoodSheet: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let slot: MealSlot
    let date: Date
    @State private var newFood = false
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { newFood = true } label: { Label("أكلة جديدة (اكتب القيم)", systemImage: "square.and.pencil") }
                }
                if !life.data.mealTemplates.isEmpty {
                    Section("القوالب") {
                        ForEach(life.data.mealTemplates) { tpl in
                            Button {
                                life.setMeal(slot, on: date, life.meal(slot, on: date) + tpl.items.map { $0.copy() })
                                dismiss()
                            } label: {
                                HStack {
                                    Text(tpl.name)
                                    Spacer()
                                    Text("\(fmt(Macros.of(tpl.items).kcal, 0)) kcal").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                Section("أكلاتي المحفوظة") {
                    ForEach(filtered) { f in
                        Button {
                            life.addFood(f, to: slot, on: date)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Thumb(file: f.imageFile, icon: "fork.knife", tint: Theme.nutrition, size: 34)
                                VStack(alignment: .leading) {
                                    Text(f.name)
                                    Text("\(fmt(f.grams, 0)) غ · \(fmt(f.kcal, 0)) kcal").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if life.dislikedMatch(f.name) != nil {
                                    Image(systemName: "hand.thumbsdown.fill").foregroundStyle(Theme.warning)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if life.data.foodLibrary.isEmpty {
                        Text("لسا ما حفظت أكلات. أي أكلة جديدة بتنحفظ هون تلقائيًا.").foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $search, prompt: "دوّر")
            .navigationTitle("زيد على \(slot.label)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } } }
            .sheet(isPresented: $newFood) {
                FoodEditor(food: FoodItem(name: ""), title: "أكلة جديدة") { f in
                    life.saveToLibrary(f)
                    life.addFood(f, to: slot, on: date)
                    dismiss()
                }
            }
        }
    }

    private var filtered: [FoodItem] {
        search.isEmpty ? life.data.foodLibrary : life.data.foodLibrary.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }
}

/// Grams + values per 100 g; the totals update live.
struct FoodEditor: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    @State var food: FoodItem
    let title: String
    let onSave: (FoodItem) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم الأكلة", text: $food.name)
                    if let bad = life.dislikedMatch(food.name) {
                        Label("هاي من الأكلات اللي ما بتحبها (\(bad))", systemImage: "hand.thumbsdown.fill")
                            .font(.footnote).foregroundStyle(Theme.warning)
                    }
                    NumberField(title: "الكمية", value: $food.grams, unit: "غ")
                }
                Section {
                    NumberField(title: "سعرات", value: $food.kcal100, unit: "kcal")
                    NumberField(title: "بروتين", value: $food.protein100, unit: "غ")
                    NumberField(title: "كربوهيدرات", value: $food.carbs100, unit: "غ")
                    NumberField(title: "دهون", value: $food.fat100, unit: "غ")
                } header: { Text("القيم لكل ١٠٠ غ") } footer: {
                    Text("انسخها من الملصق على العلبة أو من مصدر موثوق. التطبيق ما بيخمّن قيم.")
                }
                Section("المجموع لهالكمية") {
                    HStack {
                        total("kcal", food.kcal, Theme.calories)
                        total("بروتين", food.protein, Theme.protein)
                        total("كربو", food.carbs, Theme.carbs)
                        total("دهون", food.fat, Theme.fat)
                    }
                }
                Section("صورة") { PhotoField(file: $food.imageFile, icon: "fork.knife") }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") { onSave(food); dismiss() }
                        .disabled(food.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func total(_ label: String, _ v: Double, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(fmt(v, 0)).font(.headline.monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct FoodLibraryView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var editing: FoodItem?
    @State private var adding = false

    var body: some View {
        List {
            ForEach(life.data.foodLibrary) { f in
                HStack(spacing: 10) {
                    Thumb(file: f.imageFile, icon: "fork.knife", tint: Theme.nutrition, size: 36)
                    VStack(alignment: .leading) {
                        Text(f.name)
                        Text("لكل ١٠٠غ: \(fmt(f.kcal100, 0)) kcal · ب \(fmt(f.protein100)) · ك \(fmt(f.carbs100)) · د \(fmt(f.fat100))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { editing = f }
            }
            .onDelete { life.data.foodLibrary.remove(atOffsets: $0) }
        }
        .navigationTitle("أكلاتي المحفوظة")
        .toolbar { Button { adding = true } label: { Image(systemName: "plus") } }
        .sheet(item: $editing) { f in
            FoodEditor(food: f, title: "تعديل") { updated in
                if let i = life.data.foodLibrary.firstIndex(where: { $0.id == updated.id }) { life.data.foodLibrary[i] = updated }
            }
        }
        .sheet(isPresented: $adding) {
            FoodEditor(food: FoodItem(name: ""), title: "أكلة جديدة") { life.saveToLibrary($0) }
        }
    }
}

struct TemplatesView: View {
    @EnvironmentObject private var life: LifeStore

    var body: some View {
        List {
            ForEach(life.data.mealTemplates) { tpl in
                Section {
                    TextField("اسم القالب", text: Binding(
                        get: { tpl.name },
                        set: { n in if let i = life.data.mealTemplates.firstIndex(where: { $0.id == tpl.id }) { life.data.mealTemplates[i].name = n } }))
                        .font(.headline)
                    ForEach(tpl.items) { f in
                        HStack {
                            Text(f.name)
                            Spacer()
                            Text("\(fmt(f.grams, 0)) غ · \(fmt(f.kcal, 0)) kcal").foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                    let m = Macros.of(tpl.items)
                    Text("المجموع: \(fmt(m.kcal, 0)) kcal · ب \(fmt(m.protein, 0)) · ك \(fmt(m.carbs, 0)) · د \(fmt(m.fat, 0))")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("احذف القالب", role: .destructive) { life.data.mealTemplates.removeAll { $0.id == tpl.id } }
                }
            }
            if life.data.mealTemplates.isEmpty {
                Text("من أي وجبة: ⋯ ← «احفظها قالب».").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("قوالب الوجبات")
    }
}

struct FoodPreferencesView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var newLiked = ""
    @State private var newDisliked = ""

    var body: some View {
        List {
            Section {
                ForEach(life.data.liked, id: \.self) { Text("👍 \($0)") }
                    .onDelete { life.data.liked.remove(atOffsets: $0) }
                HStack {
                    TextField("زيد أكلة بتحبها", text: $newLiked)
                    Button("زيد") { add(&life.data.liked, &newLiked) }
                }
            } header: { Text("بحبها") }
            Section {
                ForEach(life.data.disliked, id: \.self) { Text("👎 \($0)") }
                    .onDelete { life.data.disliked.remove(atOffsets: $0) }
                HStack {
                    TextField("زيد أكلة ما بتحبها", text: $newDisliked)
                    Button("زيد") { add(&life.data.disliked, &newDisliked) }
                }
            } header: { Text("ما بحبها") } footer: {
                Text("أي أكلة اسمها فيه وحدة من هدول بتطلع جنبها 👎 كتنبيه.")
            }
        }
        .navigationTitle("تفضيلات الأكل")
    }

    private func add(_ list: inout [String], _ text: inout String) {
        let t = text.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty && !list.contains(t) { list.append(t) }
        text = ""
    }
}

/// The weekly meal plan: pick a weekday, then the foods (and grams) for each meal.
struct MealPlanView: View {
    @EnvironmentObject private var life: LifeStore
    @State private var weekday = LifeStore.weekday(Date())
    @State private var addingTo: MealSlot?
    @State private var copyTo = false

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(1...7, id: \.self) { wd in
                            Text(LifeStore.weekdayName(wd))
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(wd == weekday ? Theme.nutrition : Theme.cardHigh))
                                .foregroundStyle(wd == weekday ? Color.black : Color.primary)
                                .onTapGesture { weekday = wd }
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            ForEach(life.visibleSlots()) { slot in
                let foods = life.plannedFoods(slot, weekday: weekday)
                Section {
                    ForEach(foods) { p in
                        HStack {
                            Text(p.name)
                            Spacer()
                            NumberField(title: "", value: Binding(
                                get: { p.grams },
                                set: { g in
                                    var list = life.plannedFoods(slot, weekday: weekday)
                                    if let i = list.firstIndex(where: { $0.id == p.id }) { list[i].grams = g }
                                    life.setPlannedFoods(slot, weekday: weekday, list)
                                }), unit: "غ")
                                .frame(maxWidth: 140)
                        }
                    }
                    .onDelete { idx in
                        var list = foods
                        list.remove(atOffsets: idx)
                        life.setPlannedFoods(slot, weekday: weekday, list)
                    }
                    Button { addingTo = slot } label: { Label("زيد", systemImage: "plus").font(.subheadline) }
                } header: {
                    let m = Macros.of(life.plannedMeal(slot, on: dateFor(weekday)))
                    HStack {
                        Text(slot.label)
                        Spacer()
                        Text("\(fmt(m.kcal, 0)) kcal").monospacedDigit()
                    }
                }
            }

            Section {
                Button("انسخ خطة \(LifeStore.weekdayName(weekday)) لكل الأيام") { copyTo = true }
            }
        }
        .navigationTitle("خطة الأكل")
        .sheet(item: $addingTo) { slot in
            PickFoodSheet { f in
                life.setPlannedFoods(slot, weekday: weekday,
                                     life.plannedFoods(slot, weekday: weekday) + [PlannedFood(name: f.name, grams: f.grams)])
            }
        }
        .confirmationDialog("الخطة رح تنكتب فوق خطط باقي الأيام", isPresented: $copyTo, titleVisibility: .visible) {
            Button("انسخ") {
                let meals = life.weekPlan(weekday).meals
                for i in 0..<7 { life.data.week[i].meals = meals }
            }
        }
    }

    /// Any date with that weekday (used only to look the plan up).
    private func dateFor(_ wd: Int) -> Date {
        let today = Calendar.current.startOfDay(for: Date())
        let diff = (wd - LifeStore.weekday(today) + 7) % 7
        return Calendar.current.date(byAdding: .day, value: diff, to: today) ?? today
    }
}

/// Choose a saved food, or type a new name (saved with no values for now).
struct PickFoodSheet: View {
    @EnvironmentObject private var life: LifeStore
    @Environment(\.dismiss) private var dismiss
    let onPick: (FoodItem) -> Void
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("أكلة جديدة") {
                    HStack {
                        TextField("الاسم", text: $newName)
                        Button("زيد") {
                            let n = newName.trimmingCharacters(in: .whitespaces)
                            guard !n.isEmpty else { return }
                            let f = FoodItem(name: n, grams: 100)
                            life.saveToLibrary(f)
                            onPick(f)
                            dismiss()
                        }
                    }
                }
                Section("أكلاتي المحفوظة") {
                    ForEach(life.data.foodLibrary) { f in
                        Button { onPick(f); dismiss() } label: {
                            HStack {
                                Text(f.name)
                                Spacer()
                                if life.dislikedMatch(f.name) != nil {
                                    Image(systemName: "hand.thumbsdown.fill").foregroundStyle(Theme.warning)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("اختار أكلة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } } }
        }
    }
}
