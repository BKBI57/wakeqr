import SwiftUI

/// One calm look for every dashboard screen: graphite background, soft cards with a hairline,
/// muted accents (one per section). Change colours here only.
enum Theme {
    static let bg = Color(hex: 0x07080B)
    static let card = Color(hex: 0x12151B)
    static let cardHigh = Color(hex: 0x1B2029)
    static let hairline = Color.white.opacity(0.06)
    static let track = Color.white.opacity(0.08)
    static let accent = Color(hex: 0x5B9DFF)      // My Day (calm blue)
    static let accentSoft = Color(hex: 0x9CC3FF)  // lighter blue for text on dark
    static let done = Color(hex: 0x5BC8A6)        // ticked
    /// Colours for the pinned quarter-projects box (tap the palette to change it).
    static let projectColors: [Color] = [Color(hex: 0x5B9DFF), Color(hex: 0xA78BFA), Color(hex: 0xF59E5B),
                                         Color(hex: 0x5BC8A6), Color(hex: 0xF472B6), Color(hex: 0xE8C468)]
    static let fitness = Color(hex: 0xE9A66B)     // amber
    static let nutrition = Color(hex: 0x8CCB9B)   // sage
    static let progress = Color(hex: 0x94A3F5)    // periwinkle
    static let calories = Color(hex: 0xF0B987)
    static let protein = Color(hex: 0xE88C8C)
    static let carbs = Color(hex: 0xE6C36F)
    static let fat = Color(hex: 0xB3A3EE)
    static let water = Color(hex: 0x7FB8E6)
    static let steps = Color(hex: 0x7FC8D6)
    static let waist = Color(hex: 0xE39AB5)
    static let goals = Color(hex: 0x8DB6FF)       // soft blue (planner)
    static let ahd = Color(hex: 0xF0A27A)         // warm coral
    static let neutral = Color(hex: 0x9AA3AF)
    static let warning = Color(hex: 0xE9A66B)
    static let danger = Color(hex: 0xE88C8C)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
    }
}

struct SectionTitle: View {
    let title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack {
            Text(title).font(.headline).foregroundStyle(.secondary)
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
                    .background(Circle().fill(tint.opacity(0.12)))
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
        .padding(14)
        .frame(width: 140, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline))
    }

    private func changeColor(_ c: Double) -> Color {
        guard let upIsGood else { return .secondary }
        return (c > 0) == upIsGood ? Theme.nutrition : Theme.danger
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
                    .foregroundStyle(value > target * 1.1 ? Theme.warning : .secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(tint)
                        .frame(width: g.size.width * min(1, target > 0 ? value / target : 0))
                }
            }
            .frame(height: 6)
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
