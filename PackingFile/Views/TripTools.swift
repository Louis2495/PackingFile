import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import UIKit

struct ShoppingView: View {
    @EnvironmentObject private var store: TripStore
    @State private var filter = "All"
    @State private var editing: PackingItem?
    let trip: Trip

    var body: some View {
        let items = trip.items.filter { $0.purchase && (filter == "All" || ($0.purchased == (filter == "Purchased"))) }
        List {
            Section {
                Picker("Purchase status", selection: $filter) {
                    ForEach(["All", "To buy", "Purchased"], id: \.self) { Text($0) }
                }.pickerStyle(.segmented)
                Button("Add shopping item") { editing = PackingItem(name: "", purchase: true) }
                if items.isEmpty { Text("No items match this purchase status.").foregroundStyle(.secondary) }
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 7) {
                    Button { editing = item } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(item.quantity) × \(item.name)").font(.headline)
                            Text("Estimated: \((item.estimatedPrice * Double(item.quantity)).formatted(.number)) · Actual: \((item.actualPrice * Double(item.quantity)).formatted(.number))").font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.borderless)
                    if !item.notes.isEmpty { Text(item.notes).font(.caption) }
                    Button(item.purchased ? "Mark as still needed" : "Mark purchased") {
                        store.change(trip.id) {
                            if let index = $0.items.firstIndex(where: { $0.id == item.id }) { $0.items[index].purchased.toggle() }
                        }
                    }.buttonStyle(.borderless)
                }
            }
        }
        .sheet(item: $editing) { item in
            ItemEditor(item: item, bags: trip.bags, categories: trip.items.map(\.category)) { updated in
                if trip.items.contains(where: { $0.id != updated.id && $0.key == updated.key }) {
                    store.error = "This item already exists. Flag it for purchase from the packing list."
                    return false
                }
                return store.change(trip.id) {
                    if let index = $0.items.firstIndex(where: { $0.id == updated.id }) { $0.items[index] = updated }
                    else { $0.items.append(updated) }
                }
            }
        }
    }
}

struct LuggageView: View {
    @EnvironmentObject private var store: TripStore
    @State private var editing: Bag?
    let trip: Trip

    var body: some View {
        List {
            Section {
                Button("Add bag") { editing = Bag() }
                if !trip.restrictions.isEmpty { Text("Baggage restrictions: \(trip.restrictions)").font(.footnote) }
                if trip.bags.isEmpty { Text("Create a bag, then assign items in the packing item editor.").foregroundStyle(.secondary) }
            }
            ForEach(trip.bags) { bag in
                let items = trip.items.filter { $0.bag == bag.id }
                let weight = items.reduce(0) { $0 + ($1.unitWeight * Double($1.packed)) }
                Section(bag.name) {
                    LabeledContent("Estimated packed weight", value: "\(USUnits.pounds(weight).formatted(.number.precision(.fractionLength(0...2)))) lb")
                    if bag.limit > 0 {
                        LabeledContent("Weight limit", value: "\(bag.limitPounds.formatted(.number.precision(.fractionLength(0...2)))) lb")
                        if weight > bag.limit { Label("Above weight limit", systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                    }
                    if bag.capacity > 0 { LabeledContent("Capacity", value: "\(bag.capacityCubicInches.formatted(.number.precision(.fractionLength(0...2)))) in³") }
                    if !bag.dimensions.isEmpty { LabeledContent("Dimensions", value: bag.dimensions) }
                    ForEach(items) { item in LabeledContent(item.name, value: "\(item.packed)/\(item.quantity) packed") }
                    Button("Edit bag") { editing = bag }
                    Button("Remove bag", role: .destructive) {
                        store.change(trip.id) { current in
                            current.bags.removeAll { $0.id == bag.id }
                            for i in current.items.indices where current.items[i].bag == bag.id { current.items[i].bag = nil }
                            for i in current.removed.indices where current.removed[i].bag == bag.id { current.removed[i].bag = nil }
                        }
                    }
                }
            }
        }
        .sheet(item: $editing) { bag in BagEditor(bag: bag, trip: trip.id) }
    }
}

struct BagEditor: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @State var bag: Bag
    let trip: UUID
    var body: some View {
        NavigationStack {
            Form {
                TextField("Bag name", text: $bag.name)
                TextField("Dimensions", text: $bag.dimensions, prompt: Text("Length × width × height (in)"))
                NumberField("Capacity (in³)", value: $bag.capacityCubicInches)
                NumberField("Weight limit (lb)", value: $bag.limitPounds)
            }
            .navigationTitle("Bag")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        bag.name = bag.name.trimmed
                        if store.change(trip, {
                            if let index = $0.bags.firstIndex(where: { $0.id == bag.id }) { $0.bags[index] = bag }
                            else { $0.bags.append(bag) }
                        }) { dismiss() }
                    }.disabled(bag.name.trimmed.isEmpty || ![bag.capacity, bag.limit].allSatisfy { $0.isFinite && $0 >= 0 })
                }
            }
        }
    }
}

struct TimelineView: View {
    @EnvironmentObject private var store: TripStore
    @State private var editing: Reminder?
    let trip: Trip

    private var defaults: [Reminder] {
        var options = [("Book transportation", -30), ("Check passport validity", -60), ("Review visa requirements", -45),
                       ("Buy missing items", -7), ("Confirm reservations", -4), ("Check the weather", -3),
                       ("Pack for your trip", -2), ("Charge electronics", -1), ("Arrange transportation", -2)]
        if trip.transport == "Airplane" { options.append(("Check in for your flight", -1)) }
        var values = options.compactMap { title, offset -> Reminder? in
            guard let date = Calendar.current.date(byAdding: .day, value: offset, to: trip.departure),
                  let time = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: date),
                  time > Date(), !trip.reminders.contains(where: { $0.title == title }) else { return nil }
            return Reminder(title: title, date: time)
        }
        if let checkout = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: trip.returning),
           checkout > Date(), !trip.reminders.contains(where: { $0.title == "Check out of accommodations" }) {
            values.append(Reminder(title: "Check out of accommodations", date: checkout))
        }
        return values.sorted { $0.date < $1.date }
    }

    var body: some View {
        List {
            Section {
                Button("Add reminder") { editing = Reminder(date: Date().addingTimeInterval(3600)) }
                ForEach(trip.reminders.sorted { $0.date < $1.date }) { reminder in
                    Button { editing = reminder } label: { ReminderRow(reminder: reminder) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                if store.change(trip.id, { $0.reminders.removeAll { $0.id == reminder.id } }) {
                                    ReminderService.cancel([reminder.id])
                                    store.refreshReminderNotifications()
                                }
                            }
                        }
                }
            }
            if !defaults.isEmpty {
                Section("Suggested reminders") {
                    ForEach(defaults) { reminder in Button { editing = reminder } label: { ReminderRow(reminder: reminder) } }
                }
            }
        }
        .sheet(item: $editing) { reminder in ReminderEditor(reminder: reminder, trip: trip) }
    }
}

struct ReminderRow: View {
    let reminder: Reminder
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(reminder.title).foregroundStyle(.primary)
            if reminder.repeatDaily {
                Text("Daily at \(reminder.date.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary).font(.caption)
            } else { Text(reminder.date, format: .dateTime.month().day().hour().minute()).foregroundStyle(.secondary).font(.caption) }
        }
    }
}

struct ReminderEditor: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TripStore
    @State var reminder: Reminder
    let trip: Trip?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $reminder.title)
                DatePicker("Time", selection: $reminder.date, displayedComponents: reminder.repeatDaily ? .hourAndMinute : [.date, .hourAndMinute])
                Toggle("Repeat daily", isOn: $reminder.repeatDaily)
            }
            .navigationTitle("Reminder")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        reminder.title = reminder.title.trimmed
                        let value = reminder
                        if save(value) {
                            dismiss()
                            store.refreshReminderNotifications(requestPermission: true)
                        }
                    }.disabled(reminder.title.trimmed.isEmpty || (!reminder.repeatDaily && reminder.date <= Date()))
                }
            }
        }
    }

    private func save(_ reminder: Reminder) -> Bool {
        func upsert(_ reminders: inout [Reminder]) {
            if let index = reminders.firstIndex(where: { $0.id == reminder.id }) { reminders[index] = reminder }
            else { reminders.append(reminder) }
        }
        if let trip = trip { return store.change(trip.id) { upsert(&$0.reminders) } }
        var next = store.library
        upsert(&next.personalReminders)
        return store.replace(next)
    }
}

private struct TimelineEntry: Identifiable {
    let trip: Trip?
    let reminder: Reminder
    var id: UUID { reminder.id }
}

struct ReminderIndex: View {
    @EnvironmentObject private var store: TripStore
    @State private var editing: Reminder?

    var body: some View {
        let tripReminders = store.library.trips.flatMap { trip in trip.reminders.map { TimelineEntry(trip: trip, reminder: $0) } }
        let personal = store.library.personalReminders.map { TimelineEntry(trip: nil, reminder: $0) }
        let reminders = (tripReminders + personal)
            .filter { $0.reminder.repeatDaily || $0.reminder.date > Date() }
            .sorted { next($0.reminder) < next($1.reminder) }
        List {
            if reminders.isEmpty { Text("No upcoming reminders.").foregroundStyle(.secondary) }
            ForEach(reminders) { entry in
                if let trip = entry.trip {
                    NavigationLink(destination: TripDetail(id: trip.id, initial: .timeline)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(trip.name).font(.caption)
                            ReminderRow(reminder: entry.reminder)
                        }
                    }
                } else {
                    Button { editing = entry.reminder } label: { ReminderRow(reminder: entry.reminder) }
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                var next = store.library
                                next.personalReminders.removeAll { $0.id == entry.id }
                                if store.replace(next) {
                                    ReminderService.cancel([entry.id])
                                    store.refreshReminderNotifications()
                                }
                            }
                        }
                }
            }
        }
        .navigationTitle("Upcoming reminders")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    editing = Reminder(date: Date().addingTimeInterval(3600))
                } label: {
                    Image(systemName: "plus").accessibilityLabel("Add personal reminder")
                }
            }
        }
        .sheet(item: $editing) { ReminderEditor(reminder: $0, trip: nil) }
    }

    private func next(_ reminder: Reminder) -> Date {
        guard reminder.repeatDaily else { return reminder.date }
        let calendar = Calendar.current
        return calendar.nextDate(after: Date(), matching: calendar.dateComponents([.hour, .minute], from: reminder.date), matchingPolicy: .nextTime) ?? reminder.date
    }
}

struct DocumentsView: View {
    @EnvironmentObject private var store: TripStore
    @State private var search = ""
    @State private var importing = false
    @State private var camera = false
    @State private var share: SharedFile?
    let trip: Trip

    var body: some View {
        List {
            Section {
                TextField("Search documents", text: $search)
                Button("Import PDF or image") { importing = true }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Photograph document") { camera = true }
                }
                if trip.documents.isEmpty { Text("Documents stay on this device. Export a document to keep a separate copy.").font(.footnote).foregroundStyle(.secondary) }
            }
            ForEach(trip.documents.filter { search.trimmed.isEmpty || ($0.title + " " + $0.kind + " " + $0.notes).localizedCaseInsensitiveContains(search) }) { document in
                NavigationLink(destination: DocumentDetail(document: document, trip: trip.id)) {
                    VStack(alignment: .leading, spacing: 5) {
                        Label(document.title, systemImage: "doc")
                        Text(document.kind).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    Button("Export") { export(document) }.tint(.accentColor)
                    Button("Delete", role: .destructive) {
                        if store.change(trip.id, { $0.documents.removeAll { $0.id == document.id } }) { try? LocalFiles.remove(document.filename) }
                    }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
            do {
                let source = try result.get()
                let file = try LocalFiles.importFile(source)
                insert(TravelDocument(title: source.deletingPathExtension().lastPathComponent, filename: file, originalName: source.lastPathComponent))
            } catch { store.error = error.localizedDescription }
        }
        .sheet(isPresented: $camera) {
            DocumentCamera { image in
                camera = false
                guard let image = image else { return }
                do {
                    guard let data = image.jpegData(compressionQuality: 0.9) else { throw CocoaError(.fileWriteUnknown) }
                    let file = try LocalFiles.save(data, extension: "jpg")
                    insert(TravelDocument(title: "Document photo", filename: file, originalName: "Document.jpg"))
                } catch { store.error = error.localizedDescription }
            }
        }
        .sheet(item: $share) { ShareSheet(url: $0.url) }
    }

    private func insert(_ document: TravelDocument) {
        if !store.change(trip.id, { $0.documents.append(document) }) { try? LocalFiles.remove(document.filename) }
    }

    private func export(_ document: TravelDocument) {
        do { share = SharedFile(url: try LocalFiles.export(Data(contentsOf: LocalFiles.url(document.filename)), name: document.originalName)) }
        catch { store.error = error.localizedDescription }
    }
}

struct DocumentDetail: View {
    @EnvironmentObject private var store: TripStore
    @State var document: TravelDocument
    let trip: UUID

    var body: some View {
        Form {
            Section("Details") {
                TextField("Title", text: $document.title)
                Picker("Type", selection: $document.kind) {
                    ForEach(["Flight", "Boarding pass", "Hotel", "Rental car", "Insurance", "Passport or visa", "Event ticket", "Cruise", "Itinerary", "Other"], id: \.self) { Text($0) }
                }
                DatePicker("Document date", selection: $document.date, displayedComponents: .date)
                TextField("Description", text: $document.notes, axis: .vertical)
                Button("Save details") {
                    store.change(trip) {
                        if let i = $0.documents.firstIndex(where: { $0.id == document.id }) { $0.documents[i] = document }
                    }
                }.disabled(document.title.trimmed.isEmpty)
            }
            Section("Preview") {
                if let url = try? LocalFiles.url(document.filename) {
                    if url.pathExtension.lowercased() == "pdf" { PDFPreview(url: url).frame(height: 420) }
                    else if let image = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: image).resizable().scaledToFit().accessibilityLabel(document.title)
                    } else { Text("Image preview unavailable. Export the original file from the document list.") }
                }
            }
        }.navigationTitle(document.title)
    }
}

struct PDFPreview: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(url: url)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}

struct DocumentCamera: UIViewControllerRepresentable {
    let result: (UIImage?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(result: result) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let result: (UIImage?) -> Void
        init(result: @escaping (UIImage?) -> Void) { self.result = result }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { result(nil) }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            result(info[.originalImage] as? UIImage)
        }
    }
}
