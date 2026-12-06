import SwiftUI

struct PackingList: View {
    @EnvironmentObject private var store: TripStore
    @State private var search = ""
    @State private var filter = "All"
    @State private var category: String?
    @State private var editing: PackingItem?
    @State private var editMode: EditMode = .inactive
    let trip: Trip
    private var categories: [String] { Set(trip.items.map(\.category)).sorted() }
    private var visible: [PackingItem] {
        trip.items.filter { item in
            (search.trimmed.isEmpty || (item.name + " " + item.notes).localizedCaseInsensitiveContains(search))
            && (category == nil || item.category == category)
            && (filter == "All" || (filter == "Packed" ? item.complete : !item.complete))
        }
    }

    var body: some View {
        List {
            progress
            Section {
                Picker("Packing status", selection: $filter) {
                    Text("All").tag("All")
                    Text("To pack").tag("Unpacked")
                    Text("Packed").tag("Packed")
                }
                .pickerStyle(.segmented)
                .disabled(editMode == .active)
                HStack {
                    Button { editing = PackingItem(name: "") } label: {
                        Label("Add item", systemImage: "plus")
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    listOptions
                }
                TextField("Find an item", text: $search)
                    .accessibilityLabel("Search packing items")
                    .disabled(editMode == .active)
            }
            if visible.isEmpty {
                Section {
                    Text(emptyMessage).foregroundStyle(.secondary)
                    if !trip.items.isEmpty && (filter != "All" || category != nil || !search.isEmpty) {
                        Button("Show all items") { clearFilters() }
                    }
                }
            }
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
            suggestions
            if !trip.removed.isEmpty {
                Section {
                    DisclosureGroup("Recently removed") {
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
        }
        .scrollContentBackground(.hidden)
        .background(PackingPalette.paper)
        .onChange(of: categories) { if let selected = category, !$0.contains(selected) { category = nil } }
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

    private var progress: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Packing progress").font(.subheadline.weight(.semibold))
                Text(trip.items.isEmpty ? "Start your list" : "\(trip.complete) of \(trip.items.count) packed")
                    .font(.title2.bold())
                if !trip.items.isEmpty {
                    ProgressView(value: trip.progress).tint(PackingPalette.lime)
                        .accessibilityLabel("Packing progress")
                    Text(trip.complete == trip.items.count ? "All packed" : "\(trip.items.count - trip.complete) left to pack")
                        .font(.subheadline).foregroundStyle(PackingPalette.lime)
                }
            }
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 18)
                    .fill(LinearGradient(colors: [PackingPalette.ink, PackingPalette.leaf], startPoint: .leading, endPoint: .trailing))
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var listOptions: some View {
        Menu {
            Picker("Category", selection: $category) {
                Text("All categories").tag(nil as String?)
                ForEach(categories, id: \.self) { Text($0).tag(Optional($0)) }
            }.disabled(editMode == .active)
            Button("Add missing recommendations") { store.mergeRecommendations(trip.id) }
            Button(editMode == .active ? "Finish reordering" : "Reorder items") {
                clearFilters()
                editMode = editMode == .active ? .inactive : .active
            }
            Button("Mark visible items packed") { bulk(true) }.disabled(visible.isEmpty)
            Button("Mark visible items unpacked") { bulk(false) }.disabled(visible.isEmpty)
        } label: {
            Label(category ?? "List options", systemImage: "line.3.horizontal.decrease.circle")
                .font(.subheadline.weight(.medium))
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
        }
    }

    private var emptyMessage: String {
        if trip.items.isEmpty { return "Add an item or generate recommendations to start packing." }
        if filter == "Unpacked" && search.trimmed.isEmpty && category == nil { return "Everything is packed." }
        return "No items match these filters."
    }

    private func clearFilters() {
        filter = "All"
        category = nil
        search = ""
    }

    @ViewBuilder private var suggestions: some View {
        let values = Recommendations.suggestions(for: trip, profile: store.library.profile)
        if !values.isEmpty {
            Section {
                DisclosureGroup("Suggestions (\(values.count))") {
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
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }.buttonStyle(.borderless).accessibilityLabel(item.complete ? "Unpack \(item.name)" : "Pack \(item.name)")
            Button { editing = item } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).foregroundStyle(.primary)
                        if !item.notes.isEmpty { Text(item.notes).font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if item.essential { Image(systemName: "star.fill").font(.caption).foregroundColor(.orange).accessibilityLabel("Essential") }
                    if item.quantity > 1 {
                        Text("\(item.packed)/\(item.quantity)").font(.caption.weight(.medium)).monospacedDigit()
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .foregroundStyle(.secondary)
                            .background(Color.secondary.opacity(0.10), in: Capsule())
                            .accessibilityLabel("\(item.packed) of \(item.quantity) packed")
                    }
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
                    NumberField("Unit weight (lb)", value: $item.unitWeightPounds)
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
