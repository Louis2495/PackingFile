import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: TripStore
    @State private var tab = 0
    @State private var creating = false

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView { creating = true } }.tabItem { Label("Home", systemImage: "house") }.tag(0)
            NavigationStack { TripIndex(mode: .overview, create: { creating = true }) }.tabItem { Label("Trips", systemImage: "airplane") }.tag(1)
            NavigationStack { TripIndex(mode: .packing, create: { creating = true }) }.tabItem { Label("Packing", systemImage: "checklist") }.tag(2)
            NavigationStack { TripIndex(mode: .documents, create: { creating = true }) }.tabItem { Label("Documents", systemImage: "folder") }.tag(3)
            NavigationStack { ProfileView() }.tabItem { Label("Profile", systemImage: "person.crop.circle") }.tag(4)
        }
        .sheet(isPresented: $creating) {
            TripEditor(trip: Trip(), creating: true, templates: store.library.templates) { trip in
                guard store.save(trip) else { return false }
                tab = 1
                return true
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: TripStore
    var create: () -> Void
    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var active: [Trip] { store.library.trips.filter { $0.departure <= today && $0.returning >= today } }
    private var upcoming: [Trip] { store.library.trips.filter { $0.departure > today }.sorted { $0.departure < $1.departure } }
    private var recent: [Trip] { store.library.trips.filter { $0.returning < today }.sorted { $0.returning > $1.returning } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero
                if !active.isEmpty { trips("Traveling now", active) }
                if !upcoming.isEmpty { trips("Upcoming trips", Array(upcoming.prefix(4))) }
                if !recent.isEmpty { trips("Recent trips", Array(recent.prefix(3))) }
                NavigationLink(destination: ReminderIndex()) { shortcut("Timeline", "calendar.badge.clock") }
                NavigationLink(destination: TemplateIndex()) { shortcut("Packing templates", "square.on.square") }
                NavigationLink(destination: GlobalSearch()) { shortcut("Search all trips", "magnifyingglass") }
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("PackingFile")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button(action: create) { Image(systemName: "plus") }.accessibilityLabel("Create trip") } }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "suitcase.rolling.fill").font(.system(size: 31, weight: .medium)).accessibilityHidden(true)
            if let next = active.first ?? upcoming.first {
                Text(next.name).font(.largeTitle.bold())
                Text(next.destination).font(.headline)
                if next.departure > today {
                    let count = Calendar.current.dateComponents([.day], from: today, to: next.departure).day ?? 0
                    Text("\(count) days to departure")
                } else { Text("In progress") }
                ProgressView(value: next.progress).tint(.white)
                Text("\(next.items.count - next.complete) items left to pack").font(.subheadline)
                #if DEBUG
                if let day = next.weather.first { Label("\(day.condition) · \(Int(day.high))°C", systemImage: "cloud.sun") }
                #endif
                NavigationLink(destination: TripDetail(id: next.id, initial: .packing)) {
                    Text("Open packing list").fontWeight(.semibold)
                }.buttonStyle(.bordered).tint(.white)
            } else {
                Text("Ready for takeoff?").font(.largeTitle.bold())
                Text("Create a trip to get a packing list tailored to your plans.").font(.body)
                Button("Create a trip", action: create).buttonStyle(.borderedProminent).tint(.white).foregroundColor(Color(red: 0.04, green: 0.28, blue: 0.29))
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(LinearGradient(colors: [Color(red: 0.04, green: 0.32, blue: 0.33), Color(red: 0.08, green: 0.40, blue: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 25))
    }

    private func trips(_ title: String, _ values: [Trip]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.title3.bold())
            ForEach(values) { trip in
                NavigationLink(destination: TripDetail(id: trip.id)) {
                    HStack {
                        TripRow(trip: trip)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    }.padding(14).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 17))
                }.buttonStyle(.plain)
            }
        }
    }

    private func shortcut(_ name: String, _ icon: String) -> some View {
        HStack {
            Label(name, systemImage: icon).font(.headline)
            Spacer()
            Image(systemName: "chevron.right").font(.caption)
        }.padding(14).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 17))
    }
}

enum TripSection: String, CaseIterable, Identifiable {
    case overview = "Overview", packing = "Packing", shopping = "Shopping", documents = "Documents", timeline = "Timeline", bags = "Luggage"
    var id: String { rawValue }
}

struct TripRow: View {
    var trip: Trip
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(trip.name).font(.headline)
            Text(trip.destination).font(.subheadline).foregroundStyle(.secondary)
            Text(trip.departure, format: .dateTime.month(.abbreviated).day().year()).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct TripIndex: View {
    @EnvironmentObject private var store: TripStore
    @State private var term = ""
    @State private var history = false
    @State private var type: TripType?
    var mode: TripSection
    var create: () -> Void

    var body: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let shown = store.library.trips.filter { trip in
            (history ? trip.returning < today : trip.returning >= today)
            && (term.trimmed.isEmpty || (trip.name + " " + trip.destination).localizedCaseInsensitiveContains(term))
            && (type.map { trip.tags.contains($0) } ?? true)
        }.sorted { history ? $0.departure > $1.departure : $0.departure < $1.departure }
        List {
            Picker("Trips", selection: $history) { Text("Current").tag(false); Text("History").tag(true) }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            if shown.isEmpty { Text(history ? "No matching past trips." : "No matching current trips.").foregroundStyle(.secondary) }
            ForEach(shown) { trip in
                NavigationLink(destination: TripDetail(id: trip.id, initial: mode)) {
                    TripRow(trip: trip)
                }
            }
        }
        .navigationTitle(mode == .overview ? "Trips" : mode.rawValue)
        .searchable(text: $term, prompt: "Trip or destination")
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Menu {
                    Picker("Trip type", selection: $type) {
                        Text("All types").tag(nil as TripType?)
                        ForEach(TripType.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                } label: { Image(systemName: "line.3.horizontal.decrease.circle").accessibilityLabel("Filter trip type") }
                Button(action: create) { Image(systemName: "plus").accessibilityLabel("Create trip") }
            }
        }
    }
}

struct TripEditor: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TripStore
    @State var trip: Trip
    @State private var page = 0
    @State private var templateID: UUID?
    var creating: Bool
    var templates: [Template]
    var save: (Trip) -> Bool

    var body: some View {
        NavigationStack {
            Form {
                if page == 0 { basics }
                if page == 1 { activities }
                if page == 2 { travel }
                if page == 3 { review }
            }
            .navigationTitle(["Trip details", "Plans", "Travel and stay", "Packing preferences"][page])
            .safeAreaInset(edge: .bottom) {
                HStack {
                    if page > 0 { Button("Back") { page -= 1 }.buttonStyle(.bordered) }
                    Spacer()
                    if page < 3 {
                        Button("Continue") { page += 1 }.buttonStyle(.borderedProminent).disabled(page == 0 && !valid)
                    } else {
                        Button(creating ? "Create trip" : "Save changes") { submit() }.buttonStyle(.borderedProminent).disabled(!valid)
                    }
                }.padding().background(.regularMaterial)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onChange(of: trip.departure) { if trip.returning < $0 { trip.returning = $0 } }
        }
    }

    private var valid: Bool { !trip.name.trimmed.isEmpty && !trip.city.trimmed.isEmpty && trip.returning >= trip.departure }
    private var basics: some View {
        Group {
            Section("Destination") {
                TextField("Trip name", text: $trip.name)
                TextField("Destination city", text: $trip.city)
                TextField("Destination country", text: $trip.country)
                TextField("Departing from", text: $trip.origin)
                TextField("Other destinations", text: $trip.stops, axis: .vertical)
            }
            Section("Dates and travelers") {
                DatePicker("Departure", selection: $trip.departure, displayedComponents: .date)
                DatePicker("Return", selection: $trip.returning, in: trip.departure..., displayedComponents: .date)
                Text("\(trip.days) days · \(trip.nights) nights").foregroundStyle(.secondary)
                Stepper("\(trip.party) travelers", value: $trip.party, in: 1...100)
                TextField("Traveler names", text: $trip.names)
                TextField("Trip notes", text: $trip.notes, axis: .vertical)
            }
        }
    }

    private var activities: some View {
        Group {
            Section("Trip types") {
                NavigationLink("Select trip types (\(trip.types.count))") { TagPicker(values: $trip.types, all: TripType.allCases) }
            }
            Section("Activities") {
                NavigationLink("Select activities (\(trip.activities.count))") {
                    TagPicker(values: $trip.activities, all: [.beach, .camping, .hiking, .backpacking, .skiing, .snowboarding, .formal, .fitness, .sports, .themePark, .festival, .outdoor, .other])
                }
                if !trip.tags.isDisjoint(with: [.skiing, .snowboarding]) { Toggle("Rent snow equipment", isOn: $trip.rentSnowGear) }
            }
        }
    }

    private var travel: some View {
        Group {
            Section("Transportation") {
                Picker("Travel by", selection: $trip.transport) {
                    ForEach(["Airplane", "Car", "Rental car", "Train", "Bus", "Cruise ship", "Motorcycle", "Other"], id: \.self) { Text($0) }
                }
                if trip.transport == "Airplane" {
                    Toggle("Carry-on only", isOn: $trip.carryOnOnly)
                    if !trip.carryOnOnly { Toggle("Checked luggage", isOn: $trip.checkedBag) }
                    Toggle("Personal item", isOn: $trip.personalItem)
                    Toggle("International flight", isOn: $trip.internationalFlight)
                    TextField("Airline baggage restrictions", text: $trip.restrictions, axis: .vertical)
                }
                if ["Car", "Rental car", "Motorcycle"].contains(trip.transport) || trip.tags.contains(.road) {
                    TextField("Vehicle type", text: $trip.vehicle)
                    TextField("Trunk space", text: $trip.trunk)
                    Stepper("Driving duration: \(trip.drivingHours) hours", value: $trip.drivingHours, in: 0...100)
                    TextField("Road equipment", text: $trip.roadGear, axis: .vertical)
                }
            }
            Section("Accommodation") {
                Picker("Staying at", selection: $trip.accommodation) {
                    ForEach(["Hotel", "Airbnb", "Vacation rental", "Hostel", "Camping", "Cruise cabin", "Friends or family", "Other"], id: \.self) { Text($0) }
                }
                Toggle("Laundry", isOn: $trip.laundry)
                Toggle("Towels provided", isOn: $trip.towels)
                Toggle("Toiletries provided", isOn: $trip.toiletries)
                Toggle("Kitchen available", isOn: $trip.kitchen)
                Toggle("Bedding provided", isOn: $trip.bedding)
                TextField("Other requirements", text: $trip.accommodationNotes, axis: .vertical)
            }
        }
    }

    private var review: some View {
        Group {
            Section("Packing") {
                TextField("Special items, separated by commas", text: $trip.specialItems, axis: .vertical)
                Picker("Weather override", selection: $trip.manualWeather) {
                    ForEach(["Automatic", "Mild", "Rainy", "Cold or snow", "Hot and sunny"], id: \.self) { choice in
                        #if DEBUG
                        Text(choice).tag(choice)
                        #else
                        Text(choice == "Automatic" ? "Unspecified" : choice).tag(choice)
                        #endif
                    }
                }
                if creating {
                    Picker("Template", selection: $templateID) {
                        Text("None").tag(nil as UUID?)
                        ForEach(TemplateIndex.builtIn + templates) { Text($0.name).tag(Optional($0.id)) }
                    }
                }
            }
            Section { LabeledContent("Destination", value: trip.destination); LabeledContent("Duration", value: "\(trip.days) days") }
        }
    }

    private func submit() {
        trip.name = trip.name.trimmed
        trip.city = trip.city.trimmed
        trip.country = trip.country.trimmed
        if creating {
            let template = (TemplateIndex.builtIn + templates).first { $0.id == templateID }
            if let template = template { trip.types.formUnion(template.types) }
            trip.items = Recommendations.generate(for: trip, profile: store.library.profile, template: template)
            if trip.carryOnOnly { trip.bags.append(Bag(name: "Carry-on")) }
            if trip.transport == "Airplane" && !trip.carryOnOnly && trip.checkedBag { trip.bags.append(Bag(name: "Checked suitcase")) }
            if trip.transport == "Airplane" && trip.personalItem { trip.bags.append(Bag(name: "Personal item")) }
        }
        if save(trip) { dismiss() }
    }
}

struct TagPicker: View {
    @Binding var values: Set<TripType>
    var all: [TripType]
    var body: some View {
        List(all) { type in
            Toggle(type.rawValue, isOn: Binding(get: { values.contains(type) }, set: { enabled in
                if enabled { values.insert(type) } else { values.remove(type) }
            }))
        }.navigationTitle("Preferences")
    }
}
