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
}

struct Destination: Identifiable {
    var city: String
    var country: String
    var latitude: Double
    var longitude: Double
    var timeZone: String

    var id: String { "\(city), \(country)" }

    static let supported: [Destination] = [
        .init(city: "Anchorage, AK", country: "United States", latitude: 61.2181, longitude: -149.9003, timeZone: "America/Anchorage"),
        .init(city: "Atlanta, GA", country: "United States", latitude: 33.7490, longitude: -84.3880, timeZone: "America/New_York"),
        .init(city: "Austin, TX", country: "United States", latitude: 30.2672, longitude: -97.7431, timeZone: "America/Chicago"),
        .init(city: "Boston, MA", country: "United States", latitude: 42.3601, longitude: -71.0589, timeZone: "America/New_York"),
        .init(city: "Chicago, IL", country: "United States", latitude: 41.8781, longitude: -87.6298, timeZone: "America/Chicago"),
        .init(city: "Dallas, TX", country: "United States", latitude: 32.7767, longitude: -96.7970, timeZone: "America/Chicago"),
        .init(city: "Denver, CO", country: "United States", latitude: 39.7392, longitude: -104.9903, timeZone: "America/Denver"),
        .init(city: "Honolulu, HI", country: "United States", latitude: 21.3099, longitude: -157.8581, timeZone: "Pacific/Honolulu"),
        .init(city: "Las Vegas, NV", country: "United States", latitude: 36.1699, longitude: -115.1398, timeZone: "America/Los_Angeles"),
        .init(city: "Los Angeles, CA", country: "United States", latitude: 34.0522, longitude: -118.2437, timeZone: "America/Los_Angeles"),
        .init(city: "Miami, FL", country: "United States", latitude: 25.7617, longitude: -80.1918, timeZone: "America/New_York"),
        .init(city: "Nashville, TN", country: "United States", latitude: 36.1627, longitude: -86.7816, timeZone: "America/Chicago"),
        .init(city: "New Orleans, LA", country: "United States", latitude: 29.9511, longitude: -90.0715, timeZone: "America/Chicago"),
        .init(city: "New York, NY", country: "United States", latitude: 40.7128, longitude: -74.0060, timeZone: "America/New_York"),
        .init(city: "Orlando, FL", country: "United States", latitude: 28.5383, longitude: -81.3792, timeZone: "America/New_York"),
        .init(city: "Phoenix, AZ", country: "United States", latitude: 33.4484, longitude: -112.0740, timeZone: "America/Phoenix"),
        .init(city: "Salt Lake City, UT", country: "United States", latitude: 40.7608, longitude: -111.8910, timeZone: "America/Denver"),
        .init(city: "San Diego, CA", country: "United States", latitude: 32.7157, longitude: -117.1611, timeZone: "America/Los_Angeles"),
        .init(city: "San Francisco, CA", country: "United States", latitude: 37.7749, longitude: -122.4194, timeZone: "America/Los_Angeles"),
        .init(city: "Seattle, WA", country: "United States", latitude: 47.6062, longitude: -122.3321, timeZone: "America/Los_Angeles"),
        .init(city: "Washington, DC", country: "United States", latitude: 38.9072, longitude: -77.0369, timeZone: "America/New_York"),
        .init(city: "Vancouver", country: "Canada", latitude: 49.2827, longitude: -123.1207, timeZone: "America/Vancouver"),
        .init(city: "Toronto", country: "Canada", latitude: 43.6532, longitude: -79.3832, timeZone: "America/Toronto"),
        .init(city: "Cancún", country: "Mexico", latitude: 21.1619, longitude: -86.8515, timeZone: "America/Cancun"),
        .init(city: "Mexico City", country: "Mexico", latitude: 19.4326, longitude: -99.1332, timeZone: "America/Mexico_City"),
        .init(city: "London", country: "United Kingdom", latitude: 51.5072, longitude: -0.1276, timeZone: "Europe/London"),
        .init(city: "Paris", country: "France", latitude: 48.8566, longitude: 2.3522, timeZone: "Europe/Paris"),
        .init(city: "Rome", country: "Italy", latitude: 41.9028, longitude: 12.4964, timeZone: "Europe/Rome"),
        .init(city: "Barcelona", country: "Spain", latitude: 41.3874, longitude: 2.1686, timeZone: "Europe/Madrid"),
        .init(city: "Tokyo", country: "Japan", latitude: 35.6762, longitude: 139.6503, timeZone: "Asia/Tokyo"),
        .init(city: "Seoul", country: "South Korea", latitude: 37.5665, longitude: 126.9780, timeZone: "Asia/Seoul"),
        .init(city: "Bangkok", country: "Thailand", latitude: 13.7563, longitude: 100.5018, timeZone: "Asia/Bangkok"),
        .init(city: "Sydney", country: "Australia", latitude: -33.8688, longitude: 151.2093, timeZone: "Australia/Sydney"),
        .init(city: "Auckland", country: "New Zealand", latitude: -36.8509, longitude: 174.7645, timeZone: "Pacific/Auckland")
    ]
}

struct ForecastAttribution: Codable {
    var legalPage: URL
    var lightMark: URL
    var darkMark: URL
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
    var symbol: String?
    var conditionName: String?
    var condition: String {
        if let conditionName = conditionName { return conditionName }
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
    var personalReminders: [Reminder]?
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
    var weatherUpdated: Date?
    var weatherAttribution: ForecastAttribution?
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
    var supportedDestination: Destination? { Destination.supported.first { $0.city == city && $0.country == country } }
    var tags: Set<TripType> { types.union(activities) }
    var international: Bool { internationalFlight || tags.contains(.international) }
    var complete: Int { items.filter(\.complete).count }
    var progress: Double { items.isEmpty ? 0 : Double(complete) / Double(items.count) }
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
