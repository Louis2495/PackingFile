import Foundation

enum TripType: String, Codable, CaseIterable, Identifiable {
    case vacation = "Vacation", beach = "Beach vacation", business = "Business trip"
    case work = "Work travel", camping = "Camping", hiking = "Hiking", backpacking = "Backpacking"
    case skiing = "Skiing", snowboarding = "Snowboarding", cruise = "Cruise", road = "Road trip"
    case international = "International travel", domestic = "Domestic travel", weekend = "Weekend getaway"
    case wedding = "Wedding", formal = "Formal event", family = "Family vacation", themePark = "Theme park"
    case sports = "Sports trip", festival = "Concert or festival", outdoor = "Outdoor adventure"
    case study = "Study abroad", moving = "Moving", fitness = "Gym or fitness", other = "Other"
    var id: String { rawValue }
}

enum Category {
    static let standard = ["Clothing", "Shoes", "Toiletries", "Personal care", "Electronics", "Chargers and accessories", "Travel documents", "Medication and health", "Accessories", "Food and snacks", "Outdoor equipment", "Activity equipment", "Miscellaneous"]
}

// Persist the original units so existing databases and backups keep their meaning.
enum USUnits {
    static let kilogramsPerPound = 0.45359237
    static let litersPerCubicInch = 0.016387064

    static func pounds(_ kilograms: Double) -> Double { kilograms / kilogramsPerPound }
    static func cubicInches(_ liters: Double) -> Double { liters / litersPerCubicInch }
    static func fahrenheit(_ celsius: Double) -> Double { celsius * 1.8 + 32 }
    static func milesPerHour(_ kilometersPerHour: Double) -> Double { kilometersPerHour / 1.609344 }
    static func inches(_ centimeters: Double) -> Double { centimeters / 2.54 }
}

struct PackingItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var category: String = "Miscellaneous"
    var quantity = 1
    var packed = 0
    var essential = false
    var notes = ""
    var detail = ""
    var bag: UUID?
    var placement = "Unassigned"
    var unitWeight = 0.0
    var unitWeightPounds: Double {
        get { USUnits.pounds(unitWeight) }
        set { unitWeight = newValue * USUnits.kilogramsPerPound }
    }
    var purchase = false
    var purchased = false
    var estimatedPrice = 0.0
    var actualPrice = 0.0
    var complete: Bool { packed >= quantity }
    var key: String { Self.key(name) }

    static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    func reset() -> Self {
        var item = self
        item.id = UUID()
        item.packed = 0
        item.purchased = false
        item.actualPrice = 0
        item.bag = nil
        return item
    }
}

struct WeatherDay: Codable, Identifiable, Equatable {
    var id: String { date }
    var date: String
    var high: Double
    var low: Double
    var rain: Double
    var snow: Double
    var wind: Double
    var uv: Double
    var code: Int
    var condition: String {
        switch code {
        case 0: return "Clear"
        case 1...3: return "Clouds"
        case 45...48: return "Fog"
        case 51...67, 80...82: return "Rain"
        case 71...77, 85...86: return "Snow"
        case 95...99: return "Thunderstorms"
        default: return "Mixed conditions"
        }
    }
}

struct Reminder: Codable, Identifiable {
    var id = UUID()
    var title = ""
    var date = Date()
    var repeatDaily = false
}

struct Bag: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var capacity = 0.0
    var dimensions = ""
    var limit = 0.0
    var capacityCubicInches: Double {
        get { USUnits.cubicInches(capacity) }
        set { capacity = newValue * USUnits.litersPerCubicInch }
    }
    var limitPounds: Double {
        get { USUnits.pounds(limit) }
        set { limit = newValue * USUnits.kilogramsPerPound }
    }
}

struct TravelDocument: Codable, Identifiable {
    var id = UUID()
    var title: String
    var kind = "Other"
    var notes = ""
    var date = Date()
    var filename: String
    var originalName: String
}

struct Template: Codable, Identifiable {
    var id = UUID()
    var name: String
    var types: Set<TripType> = []
    var items: [PackingItem] = []
}

struct Profile: Codable {
    var changes = 1
    var rewear = true
    var extra = false
    var laundryInterval = 4
    var essentials = ""
    var toiletries = ""
    var electronics = ""
    var medical = ""
    var luggage = ""
    var habits = ""
    var brands = ""
    var favoriteCategories = ""
    var forgotten = ""
    var includePersonalItems = true
}

struct Trip: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var city = ""
    var country = ""
    var origin = ""
    var stops = ""
    var notes = ""
    var departure = Calendar.current.startOfDay(for: Date())
    var returning = Calendar.current.startOfDay(for: Date())
    var party = 1
    var names = ""
    var types: Set<TripType> = []
    var activities: Set<TripType> = []
    var transport = "Airplane"
    var accommodation = "Hotel"
    var laundry = false
    var towels = true
    var toiletries = false
    var kitchen = false
    var bedding = true
    var accommodationNotes = ""
    var carryOnOnly = false
    var checkedBag = false
    var personalItem = true
    var internationalFlight = false
    var restrictions = ""
    var vehicle = ""
    var trunk = ""
    var drivingHours = 0
    var roadGear = ""
    var rentSnowGear = true
    var specialItems = ""
    var manualWeather = "Automatic"
    var weather: [WeatherDay] = []
    var weatherPlace: String?
    var photo: String?
    var items: [PackingItem] = []
    var removed: [PackingItem] = []
    var reminders: [Reminder] = []
    var bags: [Bag] = []
    var documents: [TravelDocument] = []
    var dismissed: Set<String> = []

    var nights: Int {
        let calendar = Calendar.current
        return max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: departure), to: calendar.startOfDay(for: returning)).day ?? 0)
    }
    var days: Int { nights + 1 }
    var destination: String { [city, country].filter { !$0.isEmpty }.joined(separator: ", ") }
    var tags: Set<TripType> { types.union(activities) }
    var international: Bool { internationalFlight || tags.contains(.international) }
    var complete: Int { items.filter(\.complete).count }
    var progress: Double { items.isEmpty ? 0 : Double(complete) / Double(items.count) }

    func duplicated() -> Self {
        var trip = self
        trip.id = UUID()
        trip.name += " (copy)"
        trip.items = items.map { $0.reset() }
        trip.bags = []
        trip.documents = []
        trip.reminders = []
        trip.removed = []
        trip.dismissed = []
        trip.weather = []
        trip.weatherPlace = nil
        trip.photo = nil
        return trip
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var itemNames: [String] { split(whereSeparator: { $0 == "," || $0.isNewline }).map { String($0).trimmed }.filter { !$0.isEmpty } }
}

enum TravelError: LocalizedError {
    case noLocation, invalidResponse, invalidArchive, permission, expiredReminder
    var errorDescription: String? {
        switch self {
        case .noLocation: return "No destination matched. Try adding the country."
        case .invalidResponse: return "Weather is temporarily unavailable."
        case .invalidArchive: return "This is not a valid PackingFile backup."
        case .permission: return "Allow notifications in Settings to receive alerts. Your reminder can still be saved."
        case .expiredReminder: return "Choose a reminder time in the future."
        }
    }
}

// Trip JSON is a sharing format. The backup format separately encodes the stored values.
struct TripExport: Encodable {
    private enum CodingKeys: String, CodingKey { case measurementUnits }

    let trip: Trip

    func encode(to encoder: Encoder) throws {
        var converted = trip
        for index in converted.items.indices {
            converted.items[index].unitWeight = trip.items[index].unitWeightPounds
        }
        for index in converted.removed.indices {
            converted.removed[index].unitWeight = trip.removed[index].unitWeightPounds
        }
        for index in converted.bags.indices {
            converted.bags[index].capacity = trip.bags[index].capacityCubicInches
            converted.bags[index].limit = trip.bags[index].limitPounds
        }
        for index in converted.weather.indices {
            let day = trip.weather[index]
            converted.weather[index].high = USUnits.fahrenheit(day.high)
            converted.weather[index].low = USUnits.fahrenheit(day.low)
            converted.weather[index].wind = USUnits.milesPerHour(day.wind)
            converted.weather[index].snow = USUnits.inches(day.snow)
        }
        try converted.encode(to: encoder)
        var metadata = encoder.container(keyedBy: CodingKeys.self)
        try metadata.encode([
            "unitWeight": "lb", "limit": "lb", "capacity": "in³",
            "high": "°F", "low": "°F", "wind": "mph", "snow": "in"
        ], forKey: .measurementUnits)
    }
}
