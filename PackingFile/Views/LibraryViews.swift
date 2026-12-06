import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: TripStore

    var body: some View {
        Form {
            Section {
                Toggle("Reminder alerts", isOn: Binding(
                    get: { store.reminderAlertsEnabled },
                    set: { store.setReminderAlerts($0) }
                ))
            } header: {
                Text("Notifications")
            } footer: {
                Text("Turn alerts off to silence trip and personal reminders. Your reminders stay saved.")
            }

            Section {
                Stepper(value: preference(\.changes), in: 1...5) {
                    LabeledContent("Outfits per day", value: String(store.library.profile.changes))
                }
                Toggle("Rewear clothes", isOn: preference(\.rewear))
                Toggle("Pack spare basics", isOn: preference(\.extra))
                Stepper(value: preference(\.laundryInterval), in: 1...30) {
                    LabeledContent("Days between washes", value: String(store.library.profile.laundryInterval))
                }
            } header: {
                Text("Packing preferences")
            } footer: {
                Text("These settings guide new packing lists. Spare basics adds an extra shirt, socks, and underwear. Days between washes applies on trips with laundry.")
            }

            Section {
                NavigationLink("Privacy & Data") { PrivacyView() }
            }
        }
        .navigationTitle("Settings")
    }

    private func preference<Value>(_ key: WritableKeyPath<Profile, Value>) -> Binding<Value> {
        Binding(
            get: { store.library.profile[keyPath: key] },
            set: { value in
                var next = store.library
                next.profile[keyPath: key] = value
                store.replace(next)
            }
        )
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section {
                Text("Trips and documents stay on this device.")
                Text("Apple Weather receives your chosen destination to get the forecast.")
                Text("Delete trips in the app or delete the app to clear its local data.")
            }
            if let policy = URL(string: "https://louis2495.github.io/PackingFile/privacy.html") {
                Link("Full privacy policy", destination: policy)
            }
        }
        .navigationTitle("Privacy & Data")
    }
}
