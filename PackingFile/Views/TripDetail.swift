import SwiftUI
import PhotosUI
import UIKit

struct TripDetail: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State private var section: TripSection
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var photo: PhotosPickerItem?
    @State private var share: SharedFile?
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
                TripEditor(trip: trip, creating: false) { updated in
                    store.change(id) { current in
                        var next = updated
                        next.items = current.items; next.removed = current.removed; next.bags = current.bags
                        next.documents = current.documents; next.reminders = current.reminders; next.photo = current.photo; next.dismissed = current.dismissed
                        if current.destination == next.destination && current.departure == next.departure && current.returning == next.returning {
                            next.weather = current.weather
                            next.weatherPlace = current.weatherPlace
                            next.weatherUpdated = current.weatherUpdated
                            next.weatherAttribution = current.weatherAttribution
                        } else {
                            next.weather = []
                            next.weatherPlace = nil
                            next.weatherUpdated = nil
                            next.weatherAttribution = nil
                        }
                        current = next
                    }
                }
            }
            .sheet(item: $share) { ShareSheet(url: $0.url) }
            .confirmationDialog("Delete this trip and its local files?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete trip", role: .destructive) { store.delete(trip); if !store.library.trips.contains(where: { $0.id == id }) { dismiss() } }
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
    @Environment(\.colorScheme) private var colorScheme
    @State private var loading = false
    @State private var status: String?
    let trip: Trip

    private struct RequestID: Equatable {
        let destination: String
        let departure: Date
        let returning: Date
    }

    private var requestID: RequestID {
        RequestID(destination: trip.destination, departure: trip.departure, returning: trip.returning)
    }

    var body: some View {
        Section("Weather") {
            if let attribution = trip.weatherAttribution, !trip.weather.isEmpty {
                forecastCards(attribution)
                if trip.weather.count < trip.days {
                    Text("Forecasts cover some of your trip dates.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if loading {
                ProgressView("Updating forecast…")
            } else if let status = status {
                Text(status).font(.footnote).foregroundStyle(.secondary)
            }
            Picker("Expected conditions", selection: Binding(
                get: { trip.manualWeather },
                set: { choice in store.change(trip.id) { $0.manualWeather = choice } }
            )) {
                ForEach(["Automatic", "Mild", "Rainy", "Cold or snow", "Hot and sunny"], id: \.self) { Text($0) }
            }
        }
        .task(id: requestID) { await refresh() }
    }

    private func forecastCards(_ attribution: ForecastAttribution) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(trip.weather.sorted { $0.date < $1.date }) { day in
                        ForecastCard(day: day)
                    }
                }
                .padding(.bottom, 4)
            }
            HStack {
                Link(destination: attribution.legalPage) {
                    AsyncImage(url: colorScheme == .dark ? attribution.lightMark : attribution.darkMark) { image in
                        image.resizable().scaledToFit().frame(height: 15)
                    } placeholder: {
                        Text("Apple Weather").font(.caption)
                    }
                    .accessibilityLabel("Apple Weather attribution")
                }
                Spacer(minLength: 6)
                if let updated = trip.weatherUpdated {
                    Text("Updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    @MainActor private func refresh() async {
        status = nil
        guard let destination = trip.supportedDestination else {
            status = "Choose a supported destination in Edit trip to see its forecast."
            return
        }
        if let updated = trip.weatherUpdated, Date().timeIntervalSince(updated) < 3_600 { return }
        loading = true
        defer { loading = false }
        do {
            let result = try await ForecastService.forecast(trip, destination: destination)
            try Task.checkCancellation()
            guard let current = store.library.trips.first(where: { $0.id == trip.id }),
                  current.destination == requestID.destination, current.departure == requestID.departure,
                  current.returning == requestID.returning else { return }
            if let result = result {
                store.change(trip.id) {
                    $0.weather = result.days
                    $0.weatherPlace = destination.id
                    $0.weatherUpdated = Date()
                    $0.weatherAttribution = result.attribution
                }
            } else {
                if !current.weather.isEmpty {
                    store.change(trip.id) {
                        $0.weather = []
                        $0.weatherPlace = nil
                        $0.weatherUpdated = nil
                        $0.weatherAttribution = nil
                    }
                }
                status = "No forecast is available for these dates."
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled {
                status = trip.weatherAttribution == nil
                    ? "Forecast unavailable. You can still choose the expected conditions."
                    : "Couldn’t update the forecast. Showing the last saved forecast."
            }
        }
    }
}

private struct ForecastCard: View {
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 140
    let day: WeatherDay

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(dateLabel).font(.subheadline.weight(.semibold))
            Image(systemName: day.symbol ?? "cloud")
                .symbolRenderingMode(.multicolor)
                .font(.title2)
                .accessibilityHidden(true)
            Text(day.condition).font(.caption)
            Text("High \(temperature(day.high)) · Low \(temperature(day.low))").font(.caption.weight(.semibold))
            Text("Precipitation \(day.rain.formatted(.number.precision(.fractionLength(0))))%").font(.caption)
            Text("Wind \(USUnits.milesPerHour(day.wind).formatted(.number.precision(.fractionLength(0)))) mph").font(.caption)
        }
        .foregroundStyle(PackingPalette.ink)
        .padding(11)
        .frame(width: cardWidth, alignment: .topLeading)
        .background(PackingPalette.lime, in: RoundedRectangle(cornerRadius: 13))
        .accessibilityElement(children: .combine)
    }

    private var dateLabel: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: day.date)?.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) ?? day.date
    }

    private func temperature(_ celsius: Double) -> String {
        "\(USUnits.fahrenheit(celsius).formatted(.number.precision(.fractionLength(0))))°F"
    }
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
