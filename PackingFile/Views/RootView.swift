import SwiftUI
import UIKit

enum PackingPalette {
    static let ink = Color(red: 0.06, green: 0.27, blue: 0.25)
    static let leaf = Color(red: 0.08, green: 0.39, blue: 0.32)
    static let lime = Color(red: 0.84, green: 0.93, blue: 0.64)
    static let peach = Color(red: 0.99, green: 0.84, blue: 0.67)
    static let paper = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.07, green: 0.10, blue: 0.09, alpha: 1)
            : UIColor(red: 0.97, green: 0.96, blue: 0.92, alpha: 1)
    })
}

struct RootView: View {
    @EnvironmentObject private var store: TripStore
    @State private var tab = 0
    @State private var tripsPath: [UUID] = []
    @State private var creating = false

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                HomeView(create: { creating = true }, showTrips: { tripsPath = []; tab = 1 })
            }.tabItem { Label("Home", systemImage: "house") }.tag(0)
            NavigationStack(path: $tripsPath) {
                TripIndex(create: { creating = true })
                    .navigationDestination(for: UUID.self) { TripDetail(id: $0, initial: .packing) }
            }.tabItem { Label("Trips", systemImage: "suitcase.rolling") }.tag(1)
        }
        .sheet(isPresented: $creating) {
            TripEditor(trip: Trip(transport: "Unspecified", accommodation: "Unspecified"), creating: true) { trip in
                guard store.save(trip) else { return false }
                tripsPath = [trip.id]
                tab = 1
                return true
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: TripStore
    var create: () -> Void
    var showTrips: () -> Void
    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var planned: [Trip] {
        store.library.trips.filter { $0.returning >= today }.sorted { $0.departure < $1.departure }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero(planned.first)
                if planned.count > 1 {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Other trips").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button("See all", action: showTrips)
                        }
                        ForEach(Array(planned.dropFirst().prefix(3))) { trip in
                            NavigationLink(destination: TripDetail(id: trip.id, initial: .packing)) {
                                TripRow(trip: trip)
                                    .padding(14)
                                    .background(.background, in: RoundedRectangle(cornerRadius: 18))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                NavigationLink(destination: ReminderIndex()) {
                    HStack {
                        Image(systemName: "bell").foregroundStyle(PackingPalette.ink)
                            .frame(width: 40, height: 40)
                            .background(PackingPalette.peach, in: RoundedRectangle(cornerRadius: 12))
                        Text("Upcoming reminders").font(.headline)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(.background, in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(.plain)
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(PackingPalette.paper)
        .navigationTitle("PackingFile")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                NavigationLink(destination: PrivacyView()) {
                    Image(systemName: "hand.raised").accessibilityLabel("Privacy & Data")
                }
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if !planned.isEmpty {
                    Button(action: create) { Image(systemName: "plus").accessibilityLabel("New trip") }
                }
            }
        }
    }

    private func hero(_ trip: Trip?) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let trip = trip {
                Text(departureText(trip)).font(.subheadline.weight(.semibold)).foregroundStyle(PackingPalette.lime)
            }
            if let trip = trip {
                VStack(alignment: .leading, spacing: 4) {
                    Text(trip.name).font(.largeTitle.weight(.bold))
                    if !trip.destination.isEmpty { Text(trip.destination).font(.headline) }
                }
                ProgressView(value: trip.progress).tint(PackingPalette.lime)
                    .accessibilityLabel("Packing progress")
                Text(trip.items.isEmpty ? "No items yet" : "\(trip.complete) of \(trip.items.count) packed")
                    .font(.subheadline)
                NavigationLink(destination: TripDetail(id: trip.id, initial: .packing)) {
                    heroAction("Open packing list", icon: "arrow.right")
                }.buttonStyle(.plain)
            } else {
                Text("Ready to go?").font(.largeTitle.weight(.bold))
                Text("Add your trip to get a packing list based on your plans.")
                    .foregroundStyle(.white.opacity(0.92))
                Button(action: create) { heroAction("Plan a trip", icon: "plus") }.buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 244, alignment: .bottomLeading)
        .background {
            GeometryReader { geometry in
                Image("HomeHero")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [PackingPalette.ink.opacity(0.92), .black.opacity(0.48), .black.opacity(0.33)],
                            startPoint: .leading, endPoint: .trailing
                        )
                    }
                    .accessibilityHidden(true)
            }
            .background(PackingPalette.ink)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26))
    }

    private func heroAction(_ title: String, icon: String) -> some View {
        HStack {
            Text(title).fontWeight(.semibold)
            Spacer()
            Image(systemName: icon).accessibilityHidden(true)
        }
        .foregroundStyle(PackingPalette.ink)
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .frame(minHeight: 44)
        .background(PackingPalette.lime, in: RoundedRectangle(cornerRadius: 13))
    }

    private func departureText(_ trip: Trip) -> String {
        let days = Calendar.current.dateComponents([.day], from: today, to: trip.departure).day ?? 0
        if days < 0 { return "Traveling now" }
        if days == 0 { return "Leaves today" }
        if days == 1 { return "Leaves tomorrow" }
        return "Leaves in \(days) days"
    }
}

enum TripSection: String, CaseIterable, Identifiable {
    case overview = "Overview", packing = "Packing", shopping = "Shopping", documents = "Documents", timeline = "Timeline", bags = "Luggage"
    var id: String { rawValue }
}

struct TripRow: View {
    var trip: Trip
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin")
                .foregroundStyle(PackingPalette.ink)
                .frame(width: 38, height: 38)
                .background(PackingPalette.peach, in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(trip.name).font(.headline)
                Text(trip.destination).font(.subheadline)
                Text(trip.departure, format: .dateTime.month(.abbreviated).day().year()).font(.caption)
            }
            .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }.accessibilityElement(children: .combine)
    }
}

struct TripIndex: View {
    @EnvironmentObject private var store: TripStore
    @State private var term = ""
    @State private var history = false
    var create: () -> Void

    var body: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let shown = store.library.trips.filter { trip in
            (history ? trip.returning < today : trip.returning >= today)
            && (term.trimmed.isEmpty || (trip.name + " " + trip.destination).localizedCaseInsensitiveContains(term))
        }.sorted { history ? $0.departure > $1.departure : $0.departure < $1.departure }
        List {
            Picker("Trips", selection: $history) { Text("Current").tag(false); Text("History").tag(true) }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            if shown.isEmpty { Text(history ? "No matching past trips." : "No matching current trips.").foregroundStyle(.secondary) }
            ForEach(shown) { trip in
                NavigationLink(destination: TripDetail(id: trip.id, initial: .packing)) {
                    TripRow(trip: trip)
                }
            }
        }
        .navigationTitle("Trips")
        .searchable(text: $term, prompt: "Trip or destination")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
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
    var creating: Bool
    var save: (Trip) -> Bool

    var body: some View {
        NavigationStack {
            Form {
                if page == 0 { basics }
                if page == 1 {
                    activities
                    review
                    Section {
                        NavigationLink("Transportation and stay") {
                            Form { travel }.navigationTitle("Travel and stay")
                        }
                    }
                }
            }
            .navigationTitle(page == 0 ? "Trip details" : "Packing plan")
            .safeAreaInset(edge: .bottom) {
                HStack {
                    if page > 0 { Button("Back") { page -= 1 }.buttonStyle(.bordered) }
                    Spacer()
                    if page == 0 {
                        Button("Continue") { page += 1 }.buttonStyle(.borderedProminent).disabled(page == 0 && !valid)
                    } else {
                        Button(creating ? "Build packing list" : "Save changes") { submit() }.buttonStyle(.borderedProminent).disabled(!valid)
                    }
                }.padding().background(.regularMaterial)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onChange(of: trip.departure) { if trip.returning < $0 { trip.returning = $0 } }
        }
    }

    private var valid: Bool {
        !trip.name.trimmed.isEmpty && !trip.city.trimmed.isEmpty
            && (!creating || trip.supportedDestination != nil) && trip.returning >= trip.departure
    }
    private var basics: some View {
        Group {
            Section("Destination") {
                TextField("Trip name", text: $trip.name)
                NavigationLink {
                    DestinationPicker { destination in
                        trip.city = destination.city
                        trip.country = destination.country
                    }
                } label: {
                    LabeledContent("Destination", value: trip.destination.isEmpty ? "Choose" : trip.destination)
                }
                Text("Forecasts load automatically for the destination you choose.")
                    .font(.footnote).foregroundStyle(.secondary)

            }
            Section("Dates and travelers") {
                DatePicker("Departure", selection: $trip.departure, displayedComponents: .date)
                DatePicker("Return", selection: $trip.returning, in: trip.departure..., displayedComponents: .date)
                Text("\(trip.days) days · \(trip.nights) nights").foregroundStyle(.secondary)
                Stepper("\(trip.party) travelers", value: $trip.party, in: 1...100)
            }
            Section {
                DisclosureGroup("More trip details") {
                    TextField("Departing from", text: $trip.origin)
                    TextField("Other destinations", text: $trip.stops, axis: .vertical)
                    TextField("Traveler names", text: $trip.names)
                    TextField("Trip notes", text: $trip.notes, axis: .vertical)
                }
            }
        }
    }

    private var activities: some View {
        Group {
            Section("What are you planning?") {
                NavigationLink {
                    TagPicker(values: $trip.types, all: TripType.allCases, title: "Trip types")
                } label: {
                    LabeledContent("Trip types", value: trip.types.isEmpty ? "Optional" : String(trip.types.count))
                }
                NavigationLink {
                    TagPicker(values: $trip.activities, all: [.beach, .camping, .hiking, .backpacking, .skiing, .snowboarding, .formal, .fitness, .sports, .themePark, .festival, .outdoor, .other], title: "Activities")
                } label: {
                    LabeledContent("Activities", value: trip.activities.isEmpty ? "Optional" : String(trip.activities.count))
                }
                if !trip.tags.isDisjoint(with: [.skiing, .snowboarding]) { Toggle("Rent snow equipment", isOn: $trip.rentSnowGear) }
            }
        }
    }

    private var travel: some View {
        Group {
            Section("Transportation") {
                Picker("Travel by", selection: $trip.transport) {
                    ForEach(["Unspecified", "Airplane", "Car", "Rental car", "Train", "Bus", "Cruise ship", "Motorcycle", "Other"], id: \.self) { Text($0) }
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
                    TextField("Trunk space", text: $trip.trunk, prompt: Text("Capacity in cubic feet"))
                    Stepper("Driving duration: \(trip.drivingHours) hours", value: $trip.drivingHours, in: 0...100)
                    TextField("Road equipment", text: $trip.roadGear, axis: .vertical)
                }
            }
            Section("Accommodation") {
                Picker("Staying at", selection: $trip.accommodation) {
                    ForEach(["Unspecified", "Hotel", "Airbnb", "Vacation rental", "Hostel", "Camping", "Cruise cabin", "Friends or family", "Other"], id: \.self) { Text($0) }
                }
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
                Toggle("Laundry available", isOn: $trip.laundry)
                Picker("Expected weather", selection: $trip.manualWeather) {
                    ForEach(["Automatic", "Mild", "Rainy", "Cold or snow", "Hot and sunny"], id: \.self) { choice in
                        Text(choice).tag(choice)
                    }
                }
                TextField("Special items, separated by commas", text: $trip.specialItems, axis: .vertical)
            }
        }
    }

    private func submit() {
        trip.name = trip.name.trimmed
        trip.city = trip.city.trimmed
        trip.country = trip.country.trimmed
        if creating {
            trip.items = Recommendations.generate(for: trip, profile: store.library.profile)
            if trip.transport == "Airplane" && trip.carryOnOnly { trip.bags.append(Bag(name: "Carry-on")) }
            if trip.transport == "Airplane" && !trip.carryOnOnly && trip.checkedBag { trip.bags.append(Bag(name: "Checked suitcase")) }
            if trip.transport == "Airplane" && trip.personalItem { trip.bags.append(Bag(name: "Personal item")) }
        }
        if save(trip) { dismiss() }
    }
}

struct TagPicker: View {
    @Binding var values: Set<TripType>
    var all: [TripType]
    var title = "Trip types"
    var body: some View {
        List(all) { type in
            Toggle(type.rawValue, isOn: Binding(get: { values.contains(type) }, set: { enabled in
                if enabled { values.insert(type) } else { values.remove(type) }
            }))
        }.navigationTitle(title)
    }
}


struct DestinationPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    var select: (Destination) -> Void

    var body: some View {
        List {
            ForEach(Destination.supported.filter { search.trimmed.isEmpty || $0.id.localizedCaseInsensitiveContains(search.trimmed) }
                .sorted { $0.city.localizedStandardCompare($1.city) == .orderedAscending }) { destination in
                Button {
                    select(destination)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(destination.city).foregroundStyle(.primary)
                        Text(destination.country).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Choose destination")
        .searchable(text: $search, prompt: "City or country")
    }
}
