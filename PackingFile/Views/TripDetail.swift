import SwiftUI
import PhotosUI
import UIKit
#if DEBUG
import CoreLocation
#endif

struct TripDetail: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State private var section: TripSection
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var photo: PhotosPickerItem?
    @State private var share: SharedFile?
    @State private var templateName = ""
    @State private var makingTemplate = false
    let id: UUID

    init(id: UUID, initial: TripSection = .overview) {
        self.id = id
        _section = State(initialValue: initial)
    }

    var body: some View {
        if let trip = store.library.trips.first(where: { $0.id == id }) {
            VStack(spacing: 0) {
                sectionBar
                if isToolSelected {
                    Text(section.rawValue).font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                        .accessibilityAddTraits(.isHeader)
                }
                switch section {
                case .overview: overview(trip)
                case .packing: PackingList(trip: trip)
                case .shopping: ShoppingView(trip: trip)
                case .documents: DocumentsView(trip: trip)
                case .timeline: TimelineView(trip: trip)
                case .bags: LuggageView(trip: trip)
                }
            }
            .navigationTitle(trip.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button { editing = true } label: { Label("Edit trip", systemImage: "pencil") }
                        Button { store.save(trip.duplicated()) } label: { Label("Duplicate trip", systemImage: "plus.square.on.square") }
                        Button { templateName = trip.name; makingTemplate = true } label: { Label("Save as template", systemImage: "square.on.square") }
                        Menu("Export") {
                            Button("Packing list PDF") { export { try LocalFiles.pdf(trip) } }
                            Button("Packing list CSV") { export { try LocalFiles.csv(trip) } }
                            Button("Trip JSON") { export { try LocalFiles.export(JSONEncoder().encode(TripExport(trip: trip)), name: "Trip.json") } }
                        }
                        Button("Delete trip", role: .destructive) { confirmDelete = true }
                    } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("Trip actions") }
                }
            }
            .sheet(isPresented: $editing) {
                TripEditor(trip: trip, creating: false, templates: []) { updated in
                    store.change(id) { current in
                        var next = updated
                        next.items = current.items; next.removed = current.removed; next.bags = current.bags
                        next.documents = current.documents; next.reminders = current.reminders; next.photo = current.photo; next.dismissed = current.dismissed
                        if current.destination == next.destination && current.departure == next.departure && current.returning == next.returning {
                            next.weather = current.weather; next.weatherPlace = current.weatherPlace
                        } else { next.weather = []; next.weatherPlace = nil }
                        current = next
                    }
                }
            }
            .sheet(item: $share) { ShareSheet(url: $0.url) }
            .confirmationDialog("Delete this trip and its local files?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete trip", role: .destructive) { store.delete(trip); if !store.library.trips.contains(where: { $0.id == id }) { dismiss() } }
            }
            .alert("Save packing template", isPresented: $makingTemplate) {
                TextField("Template name", text: $templateName)
                Button("Save") {
                    if !templateName.trimmed.isEmpty {
                        var next = store.library
                        next.templates.append(Template(name: templateName.trimmed, types: trip.tags, items: trip.items.map { $0.reset() }))
                        store.replace(next)
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: photo) { selection in
                guard let selection = selection else { return }
                Task {
                    do {
                        guard let data = try await selection.loadTransferable(type: Data.self),
                              let image = UIImage(data: data), let jpg = image.jpegData(compressionQuality: 0.85) else { throw CocoaError(.fileReadCorruptFile) }
                        let name = try LocalFiles.save(jpg, extension: "jpg")
                        var previous: String?
                        if store.change(id, { previous = $0.photo; $0.photo = name }) {
                            if let previous = previous { try? LocalFiles.remove(previous) }
                        } else { try? LocalFiles.remove(name) }
                    } catch { store.error = error.localizedDescription }
                    photo = nil
                }
            }
        } else { Text("This trip is unavailable.").foregroundStyle(.secondary) }
    }

    private var sectionBar: some View {
        HStack(spacing: 8) {
            sectionButton(.packing, icon: "checklist")
            sectionButton(.overview, icon: "map")
            Menu {
                Button { section = .shopping } label: { Label("Shopping", systemImage: "cart") }
                Button { section = .documents } label: { Label("Documents", systemImage: "folder") }
                Button { section = .timeline } label: { Label("Timeline", systemImage: "calendar") }
                Button { section = .bags } label: { Label("Luggage", systemImage: "suitcase") }
            } label: {
                Text("Tools")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isToolSelected ? PackingPalette.ink : Color.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(isToolSelected ? PackingPalette.peach : Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
                    .accessibilityLabel(isToolSelected ? "Trip tools, \(section.rawValue) selected" : "Trip tools")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.background)
    }

    private var isToolSelected: Bool { section != .overview && section != .packing }

    private func sectionButton(_ option: TripSection, icon: String) -> some View {
        Button { section = option } label: {
            ViewThatFits(in: .horizontal) {
                Label(option.rawValue, systemImage: icon)
                Text(option.rawValue)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(section == option ? PackingPalette.ink : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 4)
            .background(section == option ? PackingPalette.lime : Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(section == option ? .isSelected : [])
    }

    private func overview(_ trip: Trip) -> some View {
        List {
            Section {
                if let name = trip.photo, let url = try? LocalFiles.url(name), let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 250).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                PhotosPicker(selection: $photo, matching: .images) { Label(trip.photo == nil ? "Add trip photo" : "Replace photo", systemImage: "photo") }
                TripRow(trip: trip)
                LabeledContent("Duration", value: "\(trip.days) days · \(trip.nights) nights")
                LabeledContent("Travelers", value: String(trip.party))
                if !trip.names.isEmpty { Text(trip.names) }
                if !trip.stops.isEmpty { LabeledContent("Other destinations", value: trip.stops) }
                if !trip.notes.isEmpty { Text(trip.notes) }
                ProgressView(value: trip.progress) { Text("\(trip.complete) of \(trip.items.count) packed") }
                Button("Open packing list") { section = .packing }
            }
            ForecastSection(trip: trip)
            if !trip.tags.isEmpty {
                Section("Plans") { Text(trip.tags.map(\.rawValue).sorted().joined(separator: ", ")) }
            }
        }
    }

    private func export(_ action: () throws -> URL) {
        do { share = SharedFile(url: try action()) }
        catch { store.error = error.localizedDescription }
    }
}

struct ForecastSection: View {
    @EnvironmentObject private var store: TripStore
    #if DEBUG
    @StateObject private var location = LocationService()
    @State private var loading = false
    @State private var consent: String?
    @State private var status: String?
    #endif
    let trip: Trip

    var body: some View {
        Section("Weather") {
            Picker("Expected conditions", selection: Binding(
                get: { trip.manualWeather },
                set: { choice in store.change(trip.id) { $0.manualWeather = choice } }
            )) {
                ForEach(["Automatic", "Mild", "Rainy", "Cold or snow", "Hot and sunny"], id: \.self) { choice in
                    #if DEBUG
                    Text(choice).tag(choice)
                    #else
                    Text(choice == "Automatic" ? "Unspecified" : choice).tag(choice)
                    #endif
                }
            }
            #if DEBUG
            if trip.weather.isEmpty { Text(status ?? "No forecast saved. Forecasts are available for up to 16 days.").font(.footnote).foregroundStyle(.secondary) }
            else {
                Text("Open-Meteo forecast · \(trip.weatherPlace ?? trip.destination)").font(.footnote)
                ForEach(trip.weather) { day in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(day.date) · \(day.condition)").font(.headline)
                        Text("\(USUnits.fahrenheit(day.high).formatted(.number.precision(.fractionLength(0))))° / \(USUnits.fahrenheit(day.low).formatted(.number.precision(.fractionLength(0))))°F · Rain \(Int(day.rain))%")
                        Text("Wind \(USUnits.milesPerHour(day.wind).formatted(.number.precision(.fractionLength(0)))) mph · UV \(Int(day.uv))").foregroundStyle(.secondary)
                    }.font(.subheadline)
                }
            }
            if loading { ProgressView("Fetching weather…") }
            Button("Look up destination forecast") { consent = "Destination" }.disabled(loading)
            Button("Look up current location") { consent = "Current location" }.disabled(loading)
            #else
            Text("Choose the conditions you expect to add weather-specific items.").font(.footnote).foregroundStyle(.secondary)
            #endif
            if !trip.weather.isEmpty || trip.manualWeather != "Automatic" {
                Button("Add weather recommendations") { store.mergeRecommendations(trip.id) }
            }
        }
        #if DEBUG
        .confirmationDialog("Send location to Open-Meteo?", isPresented: Binding(get: { consent != nil }, set: { if !$0 { consent = nil } }), titleVisibility: .visible) {
            Button("Look up \(consent ?? "forecast")") {
                if consent == "Current location" {
                    loading = true
                    location.request { coordinate in
                        if let coordinate = coordinate { refresh(coordinate) }
                        else { loading = false; store.error = "Current location is unavailable. You can search by destination." }
                    }
                } else { refresh(nil) }
                consent = nil
            }
        } message: { Text("Only the city search or approximate coordinates are sent. Trips and documents stay on your device.") }
        #endif
    }

    #if DEBUG
    private func refresh(_ coordinate: CLLocationCoordinate2D?) {
        loading = true
        Task {
            defer { loading = false }
            do {
                let (place, forecast) = try await ForecastService.forecast(trip, coordinate: coordinate)
                guard let current = store.library.trips.first(where: { $0.id == trip.id }),
                      current.destination == trip.destination, current.departure == trip.departure, current.returning == trip.returning else { return }
                let old = Dictionary(current.weather.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
                let changed = current.weatherPlace == place && forecast.contains { day in
                    guard let prior = old[day.date] else { return false }
                    return abs(day.high - prior.high) >= 5 || abs(day.low - prior.low) >= 5 || abs(day.rain - prior.rain) >= 35
                }
                if store.change(trip.id, { $0.weather = forecast; $0.weatherPlace = place }), changed {
                    status = "Forecast changed. Review weather recommendations."
                    await ReminderService.weatherChanged(trip: current.name)
                } else if forecast.isEmpty { status = "No forecast covers these dates. Set a manual weather override in Edit trip." }
            } catch { store.error = error.localizedDescription }
        }
    }
    #endif
}

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

struct ShareSheet: UIViewControllerRepresentable {
    var url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
