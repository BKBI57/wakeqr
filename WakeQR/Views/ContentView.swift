import SwiftUI

/// Sleep Mode and ringing take the whole screen (nothing else may be reachable while the alarm
/// is armed or ringing). Otherwise the app is five tabs: Wake QR first, then the dashboard.
struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            switch model.phase {
            case .sleeping:
                SleepModeView()
            case .ringing:
                RingingView()
            case .setup, .goodMorning:
                RootTabs()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: phaseKey)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var phaseKey: Int {
        switch model.phase {
        case .setup: 0
        case .sleeping: 1
        case .ringing: 2
        case .goodMorning: 3
        }
    }
}

enum AppTab: Int { case wake = 0, dashboard, goals, ahd, health }

/// Five tabs for three jobs: waking up (Wake QR), planning (يومي + أهدافي), and keeping the
/// pledge (عهد). Fitness, nutrition and progress live together under الصحة.
struct RootTabs: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var ahd: AhdStore
    // A launch argument (-startTab N) opens a given tab; used by the CI screenshots.
    @State private var tab = AppTab(rawValue: UserDefaults.standard.integer(forKey: "startTab")) ?? .wake
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            Group {
                if model.phase == .goodMorning { GoodMorningView() } else { SetAlarmView() }
            }
            .tabItem { Label("Wake QR", systemImage: "alarm.fill") }
            .tag(AppTab.wake)

            DashboardView()
                .tabItem { Label("يومي", systemImage: "sun.max.fill") }
                .tag(AppTab.dashboard)

            GoalsView()
                .tabItem { Label("أهدافي", systemImage: "scope") }
                .tag(AppTab.goals)

            AhdRootView()
                .tabItem { Label("عهد", systemImage: "hand.raised.fill") }
                .badge(ahd.needsAttention ? Text("!") : nil)
                .tag(AppTab.ahd)

            HealthView()
                .tabItem { Label("الصحة", systemImage: "heart.text.square.fill") }
                .tag(AppTab.health)
        }
        .tint(Theme.accent)
        .onAppear { openAhdIfWaiting() }
        .onChange(of: scenePhase) { _, p in if p == .active { openAhdIfWaiting() } }
    }

    /// An unpaid debt or unanswered questions open the Ahd tab, like opening the old Ahd app did.
    private func openAhdIfWaiting() {
        guard !UserDefaults.standard.bool(forKey: "uiPreview") else { return }
        ahd.refresh()
        if ahd.needsAttention { tab = .ahd }
    }
}
