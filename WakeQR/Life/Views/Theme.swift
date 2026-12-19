import SwiftUI

/// One look for every dashboard screen: black background, soft cards, one accent per section.
enum Theme {
    static let bg = Color.black
    static let card = Color(white: 0.11)
    static let cardHigh = Color(white: 0.16)
    static let accent = Color(red: 0.25, green: 0.78, blue: 0.72)      // dashboard teal
    static let fitness = Color(red: 1.0, green: 0.55, blue: 0.2)
    static let nutrition = Color(red: 0.45, green: 0.82, blue: 0.35)
    static let progress = Color(red: 0.5, green: 0.55, blue: 1.0)
    static let protein = Color(red: 0.95, green: 0.4, blue: 0.45)
    static let carbs = Color(red: 0.98, green: 0.75, blue: 0.25)
    static let fat = Color(red: 0.6, green: 0.5, blue: 0.95)
}

struct CardBox<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
    }
}

struct SectionTitle: View {
    let title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack {
            Text(title).font(.title3.bold())
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 4)
    }
}

/// Compact horizontal stat card: icon, big number, small label, change since last entry.
struct StatCard: View {
    let icon: String
    let value: String
    let unit: String
    let label: String
    var tint: Color = Theme.accent
    var change: Double? = nil
    /// Positive change shown green when true (steps), red when false (waist).
    var upIsGood: Bool? = nil
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(tint.opacity(0.16)))
                Spacer()
                if let change, abs(change) >= 0.05 {
                    Text((change > 0 ? "▲ " : "▼ ") + fmt(abs(change)))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(changeColor(change))
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.title2.bold().monospacedDigit())
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Text(note.map { "\(label) · \($0)" } ?? label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(width: 128, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
    }

    private func changeColor(_ c: Double) -> Color {
        guard let upIsGood else { return .secondary }
        return (c > 0) == upIsGood ? .green : .red
    }
}

/// "1400 / 2600 kcal" with a bar.
struct MacroBar: View {
    let label: String
    let value: Double
    let target: Double
    let unit: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label).font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(fmt(value, 0)) / \(fmt(target, 0)) \(unit)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(value > target * 1.1 ? .orange : .secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.2))
                    Capsule().fill(tint)
                        .frame(width: g.size.width * min(1, target > 0 ? value / target : 0))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Text field for numbers that accepts Arabic digits and a comma.
struct NumberField: View {
    let title: String
    @Binding var value: Double
    var unit: String = ""

    @State private var text = ""

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 110)
                .onChange(of: text) { _, t in
                    if let v = parseNumber(t) { value = v } else if t.isEmpty { value = 0 }
                }
            if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
        }
        .onAppear { text = value == 0 ? "" : fmt(value, 2) }
        .onChange(of: value) { _, v in
            // Value set from outside (e.g. the editor loaded saved data): show it.
            if (parseNumber(text) ?? 0) != v { text = v == 0 ? "" : fmt(v, 2) }
        }
    }
}

func parseNumber(_ s: String) -> Double? {
    let map: [Character: Character] = ["٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4", "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9", "٫": ".", ",": ".", "،": "."]
    let clean = String(s.map { map[$0] ?? $0 }).trimmingCharacters(in: .whitespaces)
    return Double(clean)
}

/// Same as NumberField for whole numbers.
struct IntField: View {
    let title: String
    @Binding var value: Int
    var unit: String = ""
    var body: some View {
        NumberField(title: title, value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), unit: unit)
    }
}

/// Minutes-after-midnight <-> DatePicker.
func minuteBinding(_ minute: Binding<Int>) -> Binding<Date> {
    Binding(
        get: { Calendar.current.date(bySettingHour: minute.wrappedValue / 60, minute: minute.wrappedValue % 60, second: 0, of: Date()) ?? Date() },
        set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            minute.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
}
