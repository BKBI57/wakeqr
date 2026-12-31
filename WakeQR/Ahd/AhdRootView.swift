import SwiftUI

/// The Ahd tab. Routing: setup first; an unpaid debt blocks the tab; then unanswered days; then home.
/// Silencing on open and re-arming on leave are handled app-wide in WakeQRApp.
struct AhdRootView: View {
    @EnvironmentObject private var store: AhdStore
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if !store.isSetUp {
                AhdSetupView()
            } else if store.totalOwed > 0 {
                AhdPayView()
            } else if let day = store.pendingDay {
                AhdCheckInView(day: day).id(day)
            } else {
                AhdHomeView()
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear { store.refresh() }
        .onReceive(ticker) { _ in store.refresh() }
    }
}

/// Shared look for the cards on every screen.
struct AhdCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.hairline))
    }
}

/// A text box for the typed sentence, with a live ✓ when it matches.
struct AhdSentenceField: View {
    let sentence: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("اكتب بإيدك: «\(sentence)»")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack {
                TextField(sentence, text: $text)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                if AhdStore.matches(text, sentence) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
            }
        }
    }
}
