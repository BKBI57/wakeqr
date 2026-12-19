import SwiftUI

@main
struct WakeQRApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var life: LifeStore = {
        let store = LifeStore()
        // CI screenshot run only: fill in sample history.
        if UserDefaults.standard.bool(forKey: "seedDemo") { store.data = LifeStore.demoData() }
        return store
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .environmentObject(life)
                .preferredColorScheme(.dark)
                .onAppear {
                    model.bootstrap()
                    RoutineReminders.sync(life.data.routine)
                }
                .onChange(of: life.data.routine) { _, routine in
                    RoutineReminders.sync(routine)
                }
        }
    }
}
