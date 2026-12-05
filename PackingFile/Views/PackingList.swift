import SwiftUI

struct PackingList: View {
    @EnvironmentObject private var store: TripStore
    @State private var search = ""
    @State private var filter = "All"
    @State private var category = "All"
    @State private var editing: PackingItem?
    @State private var editMode: EditMode = .inactive
    let trip: Trip
    private var categories: [String] { Set(trip.items.map(\.category)).sorted() }
    private var visible: [PackingItem] {
        trip.items.filter { item in
            (search.trimmed.isEmpty || (item.name + " " + item.notes).localizedCaseInsensitiveContains(search))
            && (category == "All" || item.category == category)
            && (filter == "All" || (filter == "Packed" ? item.complete : !item.complete))
        }
    }

    var body: some View {
        List {
            Section {
                ProgressView(value: trip.progress) {
                    Text("\(trip.complete) of \(trip.items.count) items packed · \(trip.progress.formatted(.percent.precision(.fractionLength(0))))").font(.headline)
                }
                TextField("Search packing items", text: $search)
                Picker("Status", selection: $filter) { ForEach(["All", "Packed", "Unpacked"], id: \.self) { Text($0) } }
                    .pickerStyle(.segmented)
                Picker("Category", selection: $category) {
                    Text("All").tag("All")
                    ForEach(categories, id: \.self) { Text($0) }
                }
                Button { editing = PackingItem(name: "") } label: { Label("Add item", systemImage: "plus") }
                Menu("List actions") {
                    Button("Add missing recommendations") { store.mergeRecommendations(trip.id) }
                    Button(editMode == .active ? "Finish reordering" : "Reorder items") {
                        filter = "All"; category = "All"; search = ""
                        editMode = editMode == .active ? .inactive : .active
                    }
                    Button("Mark visible items packed") { bulk(true) }.disabled(visible.isEmpty)
                    Button("Mark visible items unpacked") { bulk(false) }.disabled(visible.isEmpty)
                }
            }
            suggestions
            ForEach(categories, id: \.self) { label in
                let items = visible.filter { $0.category == label }
                let all = trip.items.filter { $0.category == label }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in row(item) }
                            .onMove { from, to in move(items, from: from, to: to) }
                            .onDelete { positions in for i in positions { remove(items[i]) } }
                    } header: { Text("\(label) · \(all.filter(\.complete).count)/\(all.count)") }
                }
            }
            if !trip.removed.isEmpty {
                Section("Recently removed") {
                    ForEach(trip.removed) { item in
                        Button("Restore \(item.name)") {
                            store.change(trip.id) { current in
                                if !current.items.contains(where: { $0.key == item.key }) { current.items.append(item) }
                                current.removed.removeAll { $0.id == item.id }
                            }
                        }
                    }
                }
            }
        }
        .environment(\.editMode, $editMode)
        .sheet(item: $editing) { item in
            ItemEditor(item: item, bags: trip.bags, categories: categories) { updated in
                if trip.items.contains(where: { $0.id != updated.id && $0.key == updated.key }) {
                    store.error = "That item already exists."
                    return false
                }
                return store.change(trip.id) {
                    if let index = $0.items.firstIndex(where: { $0.id == updated.id }) { $0.items[index] = updated }
                    else { $0.items.append(updated) }
                }
            }
        }
    }

    @ViewBuilder private var suggestions: some View {
        let values = Recommendations.suggestions(for: trip, profile: store.library.profile)
        if !values.isEmpty {
            Section("Suggestions") {
                ForEach(values) { value in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(value.message)
                        HStack {
                            if let item = value.item {
                                Button("Add item") { store.change(trip.id) { $0.items.append(item) } }.buttonStyle(.borderless)
                            }
                            Button("Dismiss") { store.change(trip.id) { $0.dismissed.insert(value.id) } }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }

    private func row(_ item: PackingItem) -> some View {
        HStack(spacing: 12) {
            Button {
                store.change(trip.id) {
                    if let index = $0.items.firstIndex(where: { $0.id == item.id }) {
                        $0.items[index].packed = item.complete ? 0 : item.quantity
                    }
                }
            } label: {
                Image(systemName: item.complete ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundColor(item.complete ? .accentColor : .secondary)
            }.buttonStyle(.borderless).accessibilityLabel(item.complete ? "Unpack \(item.name)" : "Pack \(item.name)")
            Button { editing = item } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).foregroundStyle(.primary)
                        if !item.notes.isEmpty { Text(item.notes).font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if item.essential { Image(systemName: "star.fill").foregroundColor(.orange).accessibilityLabel("Essential") }
                    Text("\(item.packed)/\(item.quantity)").monospacedDigit().foregroundStyle(.secondary)
                }
            }.buttonStyle(.borderless)
        }
        .swipeActions { Button("Delete", role: .destructive) { remove(item) } }
    }

    private func remove(_ item: PackingItem) {
        store.change(trip.id) {
            guard $0.items.contains(where: { $0.id == item.id }) else { return }
            $0.items.removeAll { $0.id == item.id }
            $0.removed.append(item)
        }
    }

    private func bulk(_ packed: Bool) {
        let ids = Set(visible.map(\.id))
        store.change(trip.id) { current in
            for i in current.items.indices where ids.contains(current.items[i].id) {
                current.items[i].packed = packed ? current.items[i].quantity : 0
            }
        }
    }

    private func move(_ shown: [PackingItem], from: IndexSet, to: Int) {
        var ordered = shown
        ordered.move(fromOffsets: from, toOffset: to)
        let ids = Set(shown.map(\.id))
        store.change(trip.id) { current in
            var rows = ordered.makeIterator()
            for i in current.items.indices where ids.contains(current.items[i].id) {
                if let item = rows.next() { current.items[i] = item }
            }
        }
    }
}

struct ItemEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var item: PackingItem
    var bags: [Bag]
    var categories: [String]
    var save: (PackingItem) -> Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Name", text: $item.name)
                    TextField("Category", text: $item.category)
                    Menu("Choose category") {
                        ForEach(Set(categories + Category.standard).sorted(), id: \.self) { name in Button(name) { item.category = name } }
                    }
                    Stepper("Quantity: \(item.quantity)", value: $item.quantity, in: 1...250_000)
                    Stepper("Packed: \(item.packed)", value: $item.packed, in: 0...max(1, item.quantity))
                    Toggle("Essential", isOn: $item.essential)
                    TextField("Description", text: $item.detail, axis: .vertical)
                    TextField("Notes", text: $item.notes, axis: .vertical)
                }
                Section("Luggage") {
                    Picker("Placement", selection: $item.placement) {
                        ForEach(["Unassigned", "Carry-on", "Checked"], id: \.self) { Text($0) }
                    }
                    Picker("Bag", selection: $item.bag) {
                        Text("Unassigned").tag(nil as UUID?)
                        ForEach(bags) { Text($0.name).tag(Optional($0.id)) }
                    }
                    NumberField("Unit weight (kg)", value: $item.unitWeight)
                }
                Section("Shopping") {
                    Toggle("Add to shopping list", isOn: $item.purchase)
                    if item.purchase {
                        Toggle("Purchased", isOn: $item.purchased)
                        NumberField("Estimated unit cost", value: $item.estimatedPrice)
                        NumberField("Actual unit cost", value: $item.actualPrice)
                    }
                }
            }
            .navigationTitle("Packing item")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        item.name = item.name.trimmed
                        item.category = item.category.trimmed.isEmpty ? "Miscellaneous" : item.category.trimmed
                        if save(item) { dismiss() }
                    }.disabled(item.name.trimmed.isEmpty || ![item.unitWeight, item.actualPrice, item.estimatedPrice].allSatisfy { $0.isFinite && $0 >= 0 })
                }
            }
            .onChange(of: item.quantity) { item.packed = min(item.packed, $0) }
        }
    }
}

struct NumberField: View {
    let title: String
    @Binding var value: Double
    init(_ title: String, value: Binding<Double>) { self.title = title; _value = value }
    var body: some View {
        LabeledContent(title) {
            TextField(title, value: $value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }
}
