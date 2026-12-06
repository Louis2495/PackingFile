import SwiftUI
import Charts
import UniformTypeIdentifiers

struct ProfileView: View {
    @EnvironmentObject private var store: TripStore
    @State private var share: SharedFile?
    @State private var importing = false
    @State private var confirming = false

    var body: some View {
        List {
            Section("Preferences") {
                NavigationLink("Personal packing profile") { ProfileEditor(profile: store.library.profile) }
                NavigationLink("Packing templates") { TemplateIndex() }
                NavigationLink("Compare trips") { CompareTrips() }
                NavigationLink("Travel insights") { InsightsView() }
            }
            Section("Local storage") {
                NavigationLink("Privacy and data") { PrivacyView() }
                Button("Export full backup") {
                    do { share = SharedFile(url: try Backup.export(store.library)) }
                    catch { store.error = error.localizedDescription }
                }
                Button("Restore from backup") { confirming = true }
                Text("Trips and documents are stored on this device. Removing the app can erase them. Keep a separate copy of important files. Backup ZIP files are readable by anyone who has a copy.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Profile")
        .sheet(item: $share) { ShareSheet(url: $0.url) }
        .confirmationDialog("Replace your current library?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Choose backup", role: .destructive) { importing = true }
        } message: { Text("Restoring replaces all local trips, templates, preferences and attachments. Export your current library first if you want to keep it.") }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip]) { result in
            do { try Backup.restore(result.get(), into: store) }
            catch { store.error = "Restore failed. \(error.localizedDescription)" }
        }
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section("Your information") {
                if let policy = URL(string: "https://louis2495.github.io/PackingFile/privacy.html") {
                    Link("Open privacy policy", destination: policy)
                }
                Text("PackingFile stores trips, checklists, preferences and attachments on your device. The App Store build has no account, advertising, tracking or developer data collection.")
                Text("Device backups are managed by your Apple settings. Files you export can be read by the people and apps you share them with.")
            }
            Section("Permissions") {
                Text("Camera access is optional and used to photograph documents. Local notification permission is optional and used for reminders you schedule.")
            }
            Section("Remove or export data") {
                Text("Delete trips from their trip menus. To remove all local app data, delete PackingFile from your device. Export a backup from Profile before deleting the app if you want to keep your records.")
            }
        }.navigationTitle("Privacy and data")
    }
}

struct ProfileEditor: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State var profile: Profile

    var body: some View {
        Form {
            Section("Clothing") {
                Stepper("Outfit changes per day: \(profile.changes)", value: $profile.changes, in: 1...5)
                Toggle("Rewear clothes", isOn: $profile.rewear)
                Toggle("Pack an extra change", isOn: $profile.extra)
                Stepper("Laundry every \(profile.laundryInterval) days", value: $profile.laundryInterval, in: 1...30)
            }
            Section {
                Toggle("Include my saved items in new lists", isOn: $profile.includePersonalItems)
                TextField("Usual essentials", text: $profile.essentials, axis: .vertical)
                TextField("Toiletries", text: $profile.toiletries, axis: .vertical)
                TextField("Electronics", text: $profile.electronics, axis: .vertical)
                TextField("Medical or accessibility items", text: $profile.medical, axis: .vertical)
                TextField("Frequently forgotten items", text: $profile.forgotten, axis: .vertical)
            } header: { Text("Reusable items") } footer: { Text("Separate items with commas or new lines. These settings are stored on this device and included in exported backups.") }
            Section("Travel preferences") {
                TextField("Preferred brands", text: $profile.brands)
                TextField("Preferred luggage", text: $profile.luggage)
                TextField("Travel habits", text: $profile.habits, axis: .vertical)
                TextField("Favorite categories", text: $profile.favoriteCategories)
            }
        }
        .navigationTitle("Packing profile")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    var next = store.library
                    next.profile = profile
                    if store.replace(next) { dismiss() }
                }
            }
        }
    }
}

struct TemplateIndex: View {
    @EnvironmentObject private var store: TripStore
    @State private var editing: Template?

    static let builtIn: [Template] = [
        Template(name: "Weekend trip", types: [.weekend], items: [PackingItem(name: "Small overnight bag")]),
        Template(name: "One-week vacation", types: [.vacation], items: [PackingItem(name: "Travel journal")]),
        Template(name: "Two-week vacation", types: [.vacation], items: [PackingItem(name: "Laundry bag"), PackingItem(name: "Travel detergent")]),
        Template(name: "Business trip", types: [.business]), Template(name: "Beach vacation", types: [.beach]),
        Template(name: "Camping trip", types: [.camping]), Template(name: "International vacation", types: [.international, .vacation]),
        Template(name: "Ski trip", types: [.skiing]), Template(name: "Road trip", types: [.road]),
        Template(name: "Cruise", types: [.cruise]), Template(name: "Wedding weekend", types: [.wedding, .weekend])
    ]

    var body: some View {
        List {
            Section("My templates") {
                Button("Create template") { editing = Template(name: "") }
                ForEach(store.library.templates) { template in
                    Button(template.name) { editing = template }
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                var next = store.library
                                next.templates.removeAll { $0.id == template.id }
                                store.replace(next)
                            }
                        }
                }
            }
            Section("Starter templates") {
                ForEach(Self.builtIn) { template in
                    NavigationLink(destination: TemplateDetails(template: template)) { Text(template.name) }
                }
            }
        }
        .navigationTitle("Templates")
        .sheet(item: $editing) { value in TemplateEditor(template: value) }
    }
}

struct TemplateDetails: View {
    @EnvironmentObject private var store: TripStore
    @State private var target: UUID?
    @State private var copied = false
    let template: Template
    var body: some View {
        List {
            Text(template.types.map(\.rawValue).sorted().joined(separator: ", "))
            ForEach(template.items) { Text($0.name) }
            Section {
                Picker("Apply to trip", selection: $target) {
                    Text("Choose a trip").tag(nil as UUID?)
                    ForEach(store.library.trips) { Text($0.name).tag(Optional($0.id)) }
                }
                Button("Add recommendations") {
                    if let target = target { store.mergeRecommendations(target, template: template) }
                }.disabled(target == nil)
                Button(copied ? "Saved to My templates" : "Copy to My templates") {
                    var next = store.library
                    next.templates.append(Template(name: template.name, types: template.types, items: template.items.map { $0.reset() }))
                    copied = store.replace(next)
                }.disabled(copied)
            }
        }.navigationTitle(template.name)
    }
}

struct TemplateEditor: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State var template: Template
    @State private var item: PackingItem?
    @State private var target: UUID?
    var body: some View {
        NavigationStack {
            Form {
                TextField("Template name", text: $template.name)
                NavigationLink("Trip types") { TagPicker(values: $template.types, all: TripType.allCases) }
                Section("Items") {
                    ForEach(template.items) { value in
                        Button("\(value.quantity) × \(value.name)") { item = value }
                    }.onDelete { template.items.remove(atOffsets: $0) }
                    Button("Add item") { item = PackingItem(name: "") }
                }
                Section("Use a saved template") {
                    Picker("Trip", selection: $target) {
                        Text("Choose a trip").tag(nil as UUID?)
                        ForEach(store.library.trips) { Text($0.name).tag(Optional($0.id)) }
                    }
                    Button("Apply saved version") {
                        if let target = target, let saved = store.library.templates.first(where: { $0.id == template.id }) {
                            store.mergeRecommendations(target, template: saved)
                        }
                    }.disabled(target == nil || !store.library.templates.contains { $0.id == template.id })
                }
            }
            .navigationTitle("Template")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        template.name = template.name.trimmed
                        var next = store.library
                        if let index = next.templates.firstIndex(where: { $0.id == template.id }) { next.templates[index] = template }
                        else { next.templates.append(template) }
                        if store.replace(next) { dismiss() }
                    }.disabled(template.name.trimmed.isEmpty)
                }
            }
            .sheet(item: $item) { value in
                ItemEditor(item: value, bags: [], categories: []) { edited in
                    if template.items.contains(where: { $0.id != edited.id && $0.key == edited.key }) {
                        store.error = "That item already exists in this template."
                        return false
                    }
                    if let index = template.items.firstIndex(where: { $0.id == edited.id }) { template.items[index] = edited }
                    else { template.items.append(edited) }
                    return true
                }
            }
        }
    }
}

struct GlobalSearch: View {
    @EnvironmentObject private var store: TripStore
    @State private var term = ""
    @State private var scope = "All"
    var body: some View {
        List {
            Picker("Results", selection: $scope) {
                ForEach(["All", "Trips", "Packing", "Documents", "Shopping", "Reminders", "Templates"], id: \.self) { Text($0) }
            }
            if term.trimmed.isEmpty { Text("Enter a trip, destination, item or document.").foregroundStyle(.secondary) }
            else {
                if scope == "All" || scope == "Templates" {
                    ForEach((TemplateIndex.builtIn + store.library.templates).filter { match($0.name) }) { template in
                        NavigationLink(destination: TemplateDetails(template: template)) { Label(template.name, systemImage: "square.on.square") }
                    }
                }
                ForEach(store.library.trips) { trip in
                    if (scope == "All" || scope == "Trips") && match(trip.name + " " + trip.destination + " " + trip.stops) {
                        NavigationLink(destination: TripDetail(id: trip.id)) { TripRow(trip: trip) }
                    }
                    if scope == "All" || scope == "Packing" || scope == "Shopping" {
                        ForEach(trip.items.filter { match($0.name + " " + $0.notes + " " + $0.category) && (scope != "Shopping" || $0.purchase) }) { item in
                            NavigationLink(destination: TripDetail(id: trip.id, initial: scope == "Shopping" ? .shopping : .packing)) {
                                result(item.name, trip: trip.name, icon: item.purchase ? "cart" : "checklist")
                            }
                        }
                    }
                    if scope == "All" || scope == "Documents" {
                        ForEach(trip.documents.filter { match($0.title + " " + $0.kind + " " + $0.notes) }) { document in
                            NavigationLink(destination: DocumentDetail(document: document, trip: trip.id)) { result(document.title, trip: trip.name, icon: "doc") }
                        }
                    }
                    if scope == "All" || scope == "Reminders" {
                        ForEach(trip.reminders.filter { match($0.title) }) { reminder in
                            NavigationLink(destination: TripDetail(id: trip.id, initial: .timeline)) { result(reminder.title, trip: trip.name, icon: "bell") }
                        }
                    }
                }
            }
        }.navigationTitle("Search").searchable(text: $term, prompt: "Search PackingFile")
    }

    private func result(_ title: String, trip: String, icon: String) -> some View {
        VStack(alignment: .leading) {
            Label(title, systemImage: icon)
            Text(trip).font(.caption).foregroundStyle(.secondary)
        }
    }
    private func match(_ text: String) -> Bool { text.localizedCaseInsensitiveContains(term.trimmed) }
}

struct CompareTrips: View {
    @EnvironmentObject private var store: TripStore
    @State private var first: UUID?
    @State private var second: UUID?
    var body: some View {
        List {
            select("First trip", $first)
            select("Second trip", $second)
            if let a = store.library.trips.first(where: { $0.id == first }),
               let b = store.library.trips.first(where: { $0.id == second }), a.id != b.id {
                Section("Only on \(a.name)") { differences(a, b) }
                Section("Only on \(b.name)") { differences(b, a) }
                Section("Quantity differences") {
                    ForEach(a.items) { item in
                        if let other = b.items.first(where: { $0.key == item.key }), item.quantity != other.quantity {
                            LabeledContent(item.name, value: "\(item.quantity) / \(other.quantity)")
                        }
                    }
                }
            } else { Text("Choose two different trips to compare.").foregroundStyle(.secondary) }
        }.navigationTitle("Compare trips")
    }
    private func select(_ title: String, _ value: Binding<UUID?>) -> some View {
        Picker(title, selection: value) {
            Text("Choose").tag(nil as UUID?)
            ForEach(store.library.trips) { Text($0.name).tag(Optional($0.id)) }
        }
    }
    @ViewBuilder private func differences(_ a: Trip, _ b: Trip) -> some View {
        let items = a.items.filter { item in !b.items.contains { $0.key == item.key } }
        if items.isEmpty { Text("No unique items").foregroundStyle(.secondary) }
        ForEach(items) { Text($0.name) }
    }
}

struct InsightsView: View {
    @EnvironmentObject private var store: TripStore
    var body: some View {
        let trips = store.library.trips
        let completed = trips.filter { $0.returning < Calendar.current.startOfDay(for: Date()) }
        let progress = trips.isEmpty ? 0 : trips.reduce(0) { $0 + $1.progress } / Double(trips.count)
        let packed = counts(trips.flatMap { $0.items.filter(\.complete) })
        let removed = counts(trips.flatMap(\.removed))
        let weight = trips.flatMap { trip in trip.bags.compactMap { bag -> Double? in
            let total = trip.items.filter { $0.bag == bag.id }.reduce(0) { $0 + $1.unitWeight * Double($1.packed) }
            return total > 0 ? total : nil
        } }
        List {
            Section("Travel") {
                LabeledContent("Trips taken", value: String(completed.count))
                LabeledContent("Travel days", value: String(completed.reduce(0) { $0 + $1.days }))
                LabeledContent("Average packing completion", value: progress.formatted(.percent.precision(.fractionLength(0))))
                if !weight.isEmpty { LabeledContent("Average recorded packed weight", value: "\(USUnits.pounds(weight.reduce(0, +) / Double(weight.count)).formatted(.number.precision(.fractionLength(1)))) lb") }
            }
            if !packed.isEmpty {
                Section("Most frequently packed") {
                    Chart(Array(packed.prefix(6))) { entry in
                        BarMark(x: .value("Trips packed", entry.count), y: .value("Item", entry.name))
                    }.frame(height: 170)
                    ForEach(packed.prefix(6)) { entry in
                        if !store.library.profile.essentials.itemNames.contains(where: { PackingItem.key($0) == PackingItem.key(entry.name) }) {
                            Button("Save \(entry.name) to packing profile") {
                                var next = store.library
                                next.profile.essentials = (next.profile.essentials.itemNames + [entry.name]).joined(separator: "\n")
                                store.replace(next)
                            }
                        }
                    }
                }
            }
            if !removed.isEmpty {
                Section("Most commonly removed") { ForEach(removed.prefix(6)) { LabeledContent($0.name, value: String($0.count)) } }
            }
            Section("Recorded shopping costs") {
                ForEach(trips.filter { $0.items.contains { $0.purchase && $0.purchased } }) { trip in
                    let amount = trip.items.filter { $0.purchase && $0.purchased }.reduce(0) { $0 + $1.actualPrice * Double($1.quantity) }
                    LabeledContent(trip.name, value: amount.formatted(.number.precision(.fractionLength(2))))
                }
            }
        }.navigationTitle("Insights")
    }

    private struct Count: Identifiable {
        var id: String
        var name: String
        var count: Int
    }

    private func counts(_ entries: [PackingItem]) -> [Count] {
        Dictionary(grouping: entries, by: \.key).compactMap { key, list in
            list.first.map { Count(id: key, name: $0.name, count: list.count) }
        }.sorted { $0.count == $1.count ? $0.name < $1.name : $0.count > $1.count }
    }
}
