import SwiftUI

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
