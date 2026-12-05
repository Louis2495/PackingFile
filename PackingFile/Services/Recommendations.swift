import Foundation

struct PackingSuggestion: Identifiable {
    let id: String
    let message: String
    var item: PackingItem?
}

enum Recommendations {
    static func generate(for trip: Trip, profile: Profile, template: Template? = nil) -> [PackingItem] {
        var items: [PackingItem] = []
        let people = max(1, min(100, trip.party))
        let days = min(trip.days, 366)
        let interval = trip.laundry ? min(days, max(1, profile.laundryInterval)) : days
        let extra = profile.extra ? 1 : 0
        let outfits = interval * min(5, max(1, profile.changes))
        let tags = trip.tags.union(template?.types ?? [])
        func add(_ name: String, _ category: Int, _ quantity: Int = 1, essential: Bool = false, because: String = "") {
            let key = PackingItem.key(name)
            if let index = items.firstIndex(where: { $0.key == key }) {
                items[index].quantity = max(items[index].quantity, quantity)
                items[index].essential = items[index].essential || essential
                return
            }
            items.append(PackingItem(name: name, category: Category.standard[category], quantity: quantity, essential: essential, detail: because))
        }
        func group(_ names: [String], _ category: Int, _ count: Int = 1) {
            for name in names { add(name, category, count) }
        }

        add("Underwear", 0, (outfits + extra) * people, essential: true)
        add("Socks", 0, (interval + extra) * people)
        add("Shirts", 0, ((profile.rewear ? (outfits + 1) / 2 : outfits) + extra) * people)
        add("Pants", 0, (profile.rewear ? max(1, (interval + 2) / 3) : outfits) * people)
        add("Sleepwear", 0, max(1, (interval + 4) / 5) * people)
        add("Walking shoes", 1, people)
        group(["Toothbrush", "Deodorant"], 2, people)
        add("Toothpaste", 2)
        if !trip.toiletries { group(["Shampoo", "Body wash"], 2) }
        group(["Phone", "Headphones"], 4, people)
        add("Phone charger", 5, people, essential: true)
        add("Wallet", 6, people, essential: true)
        add("Identification", 6, people, essential: true)
        add("Keys", 8)

        let forecast = trip.manualWeather == "Automatic" ? trip.weather : []
        let cold = trip.manualWeather == "Cold or snow" || forecast.contains { $0.low <= 5 }
        let hot = trip.manualWeather == "Hot and sunny" || forecast.contains { $0.high >= 26 }
        let wet = trip.manualWeather == "Rainy" || forecast.contains { $0.rain >= 50 }
        let snowy = trip.manualWeather == "Cold or snow" || forecast.contains { $0.snow > 0 }
        if cold { group(["Warm coat", "Sweater", "Thermal base layers", "Warm hat", "Gloves"], 0, people) }
        if forecast.contains(where: { $0.wind >= 35 }) { add("Windproof layer", 0, people) }
        if forecast.contains(where: { $0.high - $0.low >= 12 }) { add("Light layering top", 0, people) }
        if hot { add("Shorts", 0, max(1, (interval + 2) / 3) * people) }
        if snowy || wet { add("Waterproof shoes", 1, people) }
        if wet { add("Rain jacket", 0, people); add("Umbrella", 8) }
        if hot || forecast.contains(where: { $0.uv >= 3 }) || tags.contains(.beach) {
            add("Sunscreen", 3)
            group(["Sunglasses", "Sun hat"], 8, people)
        }
        if tags.contains(.beach) || tags.contains(.cruise) {
            group(["Swimwear", "Cover-up"], 0, people)
            add("Sandals", 1, people)
            group(["Beach bag", "Waterproof phone pouch"], 8)
            if !trip.towels { add("Beach towel", 8, people) }
        }
        if !trip.towels && !tags.contains(.beach) { add("Travel towel", 8, people) }
        if tags.contains(.camping) || trip.accommodation == "Camping" {
            group(["Tent", "Headlamp", "Spare batteries", "Insect repellent"], 10)
            group(["Sleeping bag", "Sleeping pad"], 10, people)
            if !trip.kitchen { group(["Camp stove", "Camp cookware"], 10) }
            add("First aid kit", 7)
            add("Power bank", 5)
        } else if !trip.bedding { add("Travel bedding", 8, people) }
        if !tags.isDisjoint(with: [.hiking, .backpacking, .outdoor]) {
            add("Hiking boots", 1, people)
            add("Hiking socks", 0, people)
            group(["Daypack", "Water bottle", "Offline map"], 10, people)
            add("First aid kit", 7)
            add("Trail snacks", 9, people)
            add("Rain jacket", 0, people)
        }
        if !tags.isDisjoint(with: [.skiing, .snowboarding]) {
            group(["Ski jacket", "Snow pants", "Thermal base layers", "Thermal socks", "Gloves", "Neck warmer"], 0, people)
            group(["Goggles", "Snow helmet"], 11, people)
            add("Waterproof boots", 1, people)
            if !trip.rentSnowGear {
                if tags.contains(.skiing) { group(["Skis", "Ski poles", "Ski boots"], 11, people) }
                if tags.contains(.snowboarding) { group(["Snowboard", "Snowboard boots"], 11, people) }
            }
        }
        if !tags.isDisjoint(with: [.business, .work, .study]) {
            add("Business attire", 0, people)
            group(["Laptop", "Presentation materials"], 4)
            add("Laptop charger", 5)
            group(["Business documents", "Notebook", "Pens"], 6)
            add("Dress shoes", 1, people)
        }
        if trip.international || tags.contains(.international) {
            add("Passport", 6, people, essential: true)
            add("Visa or entry authorization", 6, people, because: "Verify destination and transit requirements for each traveler.")
            group(["Travel insurance documents", "Travel itinerary", "Reservation confirmations", "Payment arrangements"], 6)
            add("Travel power adapter", 5, because: "Check outlet and voltage compatibility.")
            if !profile.medical.trimmed.isEmpty { add("Prescription documentation", 6) }
        }
        if !tags.isDisjoint(with: [.fitness, .sports]) {
            add("Workout clothing", 0, max(1, (interval + 2) / 3) * people)
            add("Athletic shoes", 1, people)
            add("Water bottle", 10, people)
        }
        if !tags.isDisjoint(with: [.formal, .wedding]) {
            group(["Formal outfit", "Formal undergarments"], 0, people)
            add("Dress shoes", 1, people)
            add("Formal accessories", 8, people)
            add("Event invitation", 6)
        }
        if tags.contains(.cruise) || trip.transport == "Cruise ship" {
            group(["Cruise reservation", "Excursion confirmations"], 6)
            add("Small day bag", 8)
        }
        if tags.contains(.road) || ["Car", "Rental car", "Motorcycle"].contains(trip.transport) {
            group(["Driver’s license", "Vehicle or rental documents"], 6)
            add("Car charger", 5)
            if trip.drivingHours >= 3 { add("Road snacks", 9, people) }
            group(trip.roadGear.itemNames, 10)
        }
        if trip.transport == "Airplane" { group(["Flight confirmation", "Boarding pass"], 6) }
        if !tags.isDisjoint(with: [.festival, .themePark]) {
            add("Admission tickets", 6)
            add("Power bank", 5)
            add("Small day bag", 8)
            add("Reusable poncho", 8, people)
        }
        if tags.contains(.moving) { group(["Keys", "Inventory", "Moving confirmation"], 6) }
        if tags.contains(.family) { add("Travel snacks", 9, people) }
        group(trip.specialItems.itemNames, 12)
        if profile.includePersonalItems {
            group(profile.essentials.itemNames + profile.forgotten.itemNames, 12)
            group(profile.toiletries.itemNames, 2)
            group(profile.electronics.itemNames, 4)
            group(profile.medical.itemNames, 7)
        }
        for item in template?.items ?? [] {
            add(item.name, Category.standard.firstIndex(of: item.category) ?? 12, item.quantity, essential: item.essential)
            if let index = items.firstIndex(where: { $0.key == item.key }) {
                if !item.notes.isEmpty { items[index].notes = item.notes }
                items[index].unitWeight = item.unitWeight
                items[index].category = item.category
            }
        }
        return items.map { source in
            var item = source
            if trip.transport == "Airplane" && (trip.carryOnOnly || item.essential || [4, 5, 6, 7].contains(Category.standard.firstIndex(of: item.category) ?? -1)) {
                item.placement = "Carry-on"
            }
            return item
        }
    }

    static func suggestions(for trip: Trip, profile: Profile) -> [PackingSuggestion] {
        let present = Set(trip.items.map(\.key))
        let deleted = Set(trip.removed.map(\.key))
        let context = generate(for: trip, profile: profile)
        let names = ["Swimwear", "Rain jacket", "Travel power adapter", "Formal outfit", "Phone charger", "Toothbrush", "Passport"]
        var suggestions = context.filter { names.contains($0.name) && !present.contains($0.key) && !deleted.contains($0.key) }
            .map { PackingSuggestion(id: $0.key, message: "Consider adding \($0.name.lowercased()) for this trip.", item: $0) }
        if trip.towels && trip.items.contains(where: { ["travel towel", "beach towel"].contains($0.key) }) {
            suggestions.append(PackingSuggestion(id: "provided-towels", message: "Your accommodation provides towels. Check whether you need to bring one."))
        }
        if trip.days >= 10 && !trip.laundry {
            suggestions.append(PackingSuggestion(id: "laundry", message: "Review clothing quantities for \(trip.days) days without laundry."))
        }
        return suggestions.filter { !trip.dismissed.contains($0.id) }
    }
}
