import SwiftUI

/// The daily questions for one day. "No" has to be typed as a full sentence; "yes" is one tap.
struct AhdCheckInView: View {
    @EnvironmentObject private var store: AhdStore
    @Environment(\.dismiss) private var dismiss
    let day: Date
    @State private var answers: [Int: Bool] = [:]
    @State private var typed: [Int: String] = [:]

    private var ready: Bool {
        store.habits(askedOn: day).allSatisfy { h in
            switch answers[h.id] {
            case true?: return true
            case false?: return AhdStore.matches(typed[h.id] ?? "", AhdStore.cleanSentence)
            case nil: return false
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("🤝 أسئلة \(store.dayLabel(day))")
                    .font(.title.bold())
                    .padding(.top, 24)

                ForEach(store.habits.filter { h in !store.habits(askedOn: day).contains { $0.id == h.id } }) { habit in
                    AhdCard {
                        Text("\(habit.title): \(store.dayLabel(day)) يوم مسموح 🍽️")
                            .font(.headline)
                    }
                }

                ForEach(store.habits(askedOn: day)) { habit in
                    AhdCard {
                        Text("\(habit.title): هل عملتها \(store.dayLabel(day))؟")
                            .font(.headline)

                        HStack(spacing: 10) {
                            choice("لا، ما عملتها", selected: answers[habit.id] == false, tint: .green) {
                                answers[habit.id] = false
                            }
                            choice("نعم، عملتها", selected: answers[habit.id] == true, tint: .red) {
                                answers[habit.id] = true
                            }
                        }

                        if answers[habit.id] == false {
                            AhdSentenceField(sentence: AhdStore.cleanSentence, text: Binding(
                                get: { typed[habit.id] ?? "" },
                                set: { typed[habit.id] = $0 }))
                            Text("المبلغ بيضل \(habit.current) دينار 👍")
                                .font(.footnote.bold())
                                .foregroundStyle(.green)
                        } else if answers[habit.id] == true {
                            Text(habit.step > 0
                                 ? "رح يصير عليك \(habit.current) دينار لـ\(store.partnerName)، والمرة الجاية بتصير \(habit.current + habit.step)"
                                 : "رح يصير عليك \(habit.current) دينار لـ\(store.partnerName)")
                                .font(.footnote.bold())
                                .foregroundStyle(.red)
                        }
                    }
                }

                Button {
                    store.submit(day: day, didIt: answers)
                    dismiss()
                } label: {
                    Text("سجّل")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!ready)

                Text("كون صادق مع حالك — ما حدا بيشوف هالشاشة غيرك.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
    }

    private func choice(_ label: String, selected: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? tint.opacity(0.35) : Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(selected ? tint : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}
