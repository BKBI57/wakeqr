import SwiftUI
import UIKit

@main
struct WakeQRApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var life: LifeStore = {
        let store = LifeStore()
        // CI screenshot run only: fill in sample history.
        if UserDefaults.standard.bool(forKey: "seedDemo") { store.data = LifeStore.demoData() }
        return store
    }()
    @StateObject private var ahd: AhdStore = {
        let store = AhdStore()
        // CI screenshot run only: skip Ahd's first-run setup.
        if UserDefaults.standard.bool(forKey: "seedDemo"), !store.isSetUp {
            store.setUp(me: "barakat", habits: [
                AhdHabit(id: 1, title: "العهد الأول", start: 5, step: 2, current: 5),
                AhdHabit(id: 2, title: "الأكل الجاهز من برّا", start: 1, step: 0, current: 1, allowedWeekday: 2),
            ], checkHour: 21)
        }
        return store
    }()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .environmentObject(life)
                .environmentObject(ahd)
                .preferredColorScheme(.dark)
                .onAppear {
                    model.bootstrap()
                    updateGate()
                    AhdAlarmRinger.cancelAll()
                    if !UserDefaults.standard.bool(forKey: "uiPreview") {
                        Task { await AhdAlarmRinger.authorize() }
                    }
                }
                .onChange(of: life.data.routine) { _, _ in syncReminders() }
                .onChange(of: life.data.goals) { _, _ in GoalReminders.sync(life) }
                .onChange(of: life.data.planner) { _, _ in GoalReminders.sync(life); DayReminders.sync(life) }
                .onChange(of: life.data.days) { _, _ in DayReminders.sync(life) }
                .onChange(of: model.phase) { _, _ in updateGate() }
                .onChange(of: model.followUpDeadline) { _, _ in updateGate() }
                .onChange(of: scenePhase) { _, phase in handle(phase) }
        }
    }

    /// The alarm owns the notification budget while it is armed, ringing or waiting on its
    /// follow-up; everything else is cleared then and rebuilt afterwards.
    private func updateGate() {
        let active = model.phase == .sleeping || model.phase == .ringing || model.followUpDeadline != nil
        ReminderGate.alarmActive = active
        if active {
            ReminderGate.clearOthers()
            AhdAlarmRinger.cancelAll()
        }
        syncReminders()
    }

    private func syncReminders() {
        RoutineReminders.sync(life.data.routine, paused: ReminderGate.alarmActive)
        AhdNotifier.reschedule(ahd)
        GoalReminders.sync(life)
        DayReminders.sync(life)
    }

    private func handle(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // Opening the app is what silences Ahd's system alarms.
            ahd.refresh()
            AhdAlarmRinger.cancelAll()
            GoalReminders.sync(life)
            DayReminders.sync(life)
        case .background:
            // Leaving: Ahd rings again later if something is unanswered or unpaid, and at the next
            // question times — but never while the wake-up alarm is armed (Sleep Mode hides the
            // tabs, so those rings could not be answered).
            guard !ReminderGate.alarmActive else { return }
            let plan = ahd.alarmPlan()
            let bg = UIApplication.shared.beginBackgroundTask()
            Task {
                await AhdAlarmRinger.schedule(plan)
                UIApplication.shared.endBackgroundTask(bg)
            }
        default:
            break
        }
    }
}
