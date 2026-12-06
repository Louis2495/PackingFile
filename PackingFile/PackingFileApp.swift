import SwiftUI

@main
@MainActor
struct PackingFileApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TripStore()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onChange(of: scenePhase) { phase in
                    if phase == .active { store.refreshReminderNotifications() }
                }
                .alert("PackingFile", isPresented: Binding(
                    get: { store.error != nil }, set: { if !$0 { store.error = nil } }
                ), actions: { Button("OK", role: .cancel) { store.error = nil } },
                   message: { Text(store.error ?? "") })
        }
    }
}
