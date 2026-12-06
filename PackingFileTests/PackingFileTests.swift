import Foundation
import XCTest
@testable import PackingFile

final class PackingFileTests: XCTestCase {
    private func sample() -> Trip {
        var trip = Trip(name: "A week away", city: "Vancouver", country: "Canada")
        trip.returning = Calendar.current.date(byAdding: .day, value: 6, to: trip.departure)!
        return trip
    }

    func testDurationLaundryAndTravelers() {
        var trip = sample()
        XCTAssertEqual(trip.days, 7)
        XCTAssertEqual(trip.nights, 6)
        trip.party = 2
        XCTAssertEqual(Recommendations.generate(for: trip, profile: Profile()).first { $0.name == "Underwear" }?.quantity, 14)
        trip.laundry = true
        XCTAssertEqual(Recommendations.generate(for: trip, profile: Profile()).first { $0.name == "Underwear" }?.quantity, 8)
    }

    func testDistinctWeatherAndActivityRules() {
        var trip = sample()
        trip.types = [.skiing, .snowboarding, .international]
        trip.rentSnowGear = false
        trip.manualWeather = "Cold or snow"
        let winter = Recommendations.generate(for: trip, profile: Profile())
        let winterNames = Set(winter.map(\.name))
        XCTAssertTrue(["Snowboard", "Skis", "Thermal base layers", "Passport"].allSatisfy(winterNames.contains))
        XCTAssertFalse(winterNames.contains("Swimwear"))
        XCTAssertEqual(winterNames.count, winter.count)
        trip.types = [.beach]
        trip.manualWeather = "Hot and sunny"
        let summerNames = Recommendations.generate(for: trip, profile: Profile()).map(\.name)
        XCTAssertTrue(summerNames.contains("Swimwear"))
        XCTAssertFalse(summerNames.contains("Snowboard"))
    }

    func testOverlappingProfileItems() {
        let trip = sample()
        let profile = Profile(essentials: "phone charger, toothbrush", forgotten: "PHONE CHARGER")
        let items = Recommendations.generate(for: trip, profile: profile)
        let matches = items.filter { $0.key == "phone charger" }
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.quantity, 1)
        XCTAssertEqual(matches.first?.essential, true)
    }

    func testForecastAndManualOverride() {
        var trip = sample()
        trip.weather = [WeatherDay(date: "2027-01-01", high: 12, low: 2, rain: 80, snow: 0, wind: 45, uv: 1, code: 61)]
        let generated = Recommendations.generate(for: trip, profile: Profile())
        XCTAssertTrue(generated.contains { $0.name == "Rain jacket" })
        XCTAssertTrue(generated.contains { $0.name == "Windproof layer" })
        trip.manualWeather = "Mild"
        XCTAssertFalse(Recommendations.generate(for: trip, profile: Profile()).contains { $0.name == "Rain jacket" })
    }

    func testPackingProgress() {
        var trip = sample()
        trip.items = [PackingItem(name: "Camera", quantity: 2, packed: 2, purchase: true, purchased: true), PackingItem(name: "Books", quantity: 2, packed: 1)]
        XCTAssertEqual(trip.progress, 0.5)
    }

    func testArchiveRoundTripAndCorruption() throws {
        let files = ["library.json": Data("packing".utf8), "media/test": Data([0, 1, 2, 255])]
        var zip = try StoredZIP.encode(files)
        XCTAssertEqual(try StoredZIP.decode(zip), files)
        zip[42] ^= 0xff
        XCTAssertThrowsError(try StoredZIP.decode(zip))
        XCTAssertThrowsError(try StoredZIP.decode(Data(zip.dropLast())))
    }

    func testUSMeasurementsPreserveStoredUnitsAndLabelTripExport() throws {
        let item = PackingItem(name: "Camera", unitWeight: 0.45359237)
        var trip = sample()
        trip.items = [item]
        trip.removed = [PackingItem(name: "Tripod", unitWeight: item.unitWeight)]
        var bag = Bag(name: "Carry-on", capacity: 32.774128, limit: 9.0718474)
        XCTAssertEqual(bag.capacityCubicInches, 2_000, accuracy: 0.000_001)
        XCTAssertEqual(bag.limitPounds, 20, accuracy: 0.000_001)
        bag.limitPounds = 25
        XCTAssertEqual(bag.limit, 11.33980925, accuracy: 0.000_001)
        trip.bags = [bag]
        trip.weather = [WeatherDay(date: "2027-01-01", high: 20, low: -5, rain: 80, snow: 5.08, wind: 32.18688, uv: 1, code: 61)]

        let original = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
        XCTAssertEqual(original.items.first?.unitWeight, 0.45359237)
        XCTAssertEqual(original.weather.first?.high, 20)
        XCTAssertEqual(original.bags.first?.capacity, 32.774128)

        let json = try JSONEncoder().encode(TripExport(trip: trip))
        let export = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        let units = try XCTUnwrap(export["measurementUnits"] as? [String: String])
        XCTAssertEqual(units["high"], "°F")
        XCTAssertEqual(units["capacity"], "in³")
        XCTAssertEqual(units["wind"], "mph")
        let exported = try JSONDecoder().decode(Trip.self, from: json)
        XCTAssertEqual(try XCTUnwrap(exported.items.first?.unitWeight), 1, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.removed.first?.unitWeight), 1, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.bags.first?.capacity), 2_000, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.weather.first?.high), 68, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.weather.first?.low), 23, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.weather.first?.wind), 20, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(exported.weather.first?.snow), 2, accuracy: 0.000_001)
    }

    @MainActor
    func testPersistentStoreReopenWithMultipleTrips() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Test.sqlite")
        var trip = sample()
        trip.items = [PackingItem(name: "Custom camera", quantity: 2, purchase: true, actualPrice: 15)]
        trip.bags = [Bag(name: "Duffel")]
        trip.items[0].bag = trip.bags[0].id
        trip.reminders = [Reminder(title: "Pack")]
        do {
            let store = TripStore(url: url)
            XCTAssertTrue(store.save(trip), store.error ?? "")
            XCTAssertTrue(store.save(Trip(name: "Second trip", city: "Ottawa")), store.error ?? "")
            XCTAssertTrue(store.reminderAlertsEnabled)
            var next = store.library
            next.profile.reminderAlertsEnabled = false
            next.personalReminders = [Reminder(title: "Charge phone")]
            XCTAssertTrue(store.replace(next), store.error ?? "")
            XCTAssertTrue(store.change(trip.id) { $0.city = "Victoria"; $0.items[0].packed = 2 })
        }
        let loaded = TripStore(url: url)
        XCTAssertEqual(loaded.library.trips.count, 2, loaded.error ?? "")
        XCTAssertFalse(loaded.reminderAlertsEnabled)
        XCTAssertEqual(loaded.library.personalReminders.first?.title, "Charge phone")
        XCTAssertEqual(loaded.library.trips.first?.city, "Victoria")
        XCTAssertEqual(loaded.library.trips.first?.items.first?.actualPrice, 15)
        XCTAssertEqual(loaded.library.trips.first?.items.first?.bag, trip.bags[0].id)
        XCTAssertEqual(loaded.library.trips.first?.progress, 1)
        XCTAssertEqual(loaded.library.trips.first?.reminders.first?.title, "Pack")
    }

    @MainActor
    func testBackupRestoresDocumentBytesWithLegacyTemplates() throws {
        let store = TripStore(memory: true)
        var trip = sample()
        let bytes = Data([12, 34, 56])
        let filename = try LocalFiles.save(bytes, extension: "pdf")
        defer { try? LocalFiles.remove(filename) }
        trip.documents = [TravelDocument(title: "Reservation", filename: filename, originalName: "Reservation.pdf")]
        XCTAssertTrue(store.save(trip), store.error ?? "")
        let backup = try Backup.export(store.library)
        defer { try? FileManager.default.removeItem(at: backup.deletingLastPathComponent()) }
        var entries = try StoredZIP.decode(Data(contentsOf: backup))
        let json = try XCTUnwrap(entries["library.json"])
        var manifest = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        var library = try XCTUnwrap(manifest["library"] as? [String: Any])
        XCTAssertNil(library["templates"])
        library["templates"] = [["name": "Legacy template", "items": []]]
        manifest["library"] = library
        entries["library.json"] = try JSONSerialization.data(withJSONObject: manifest)
        try StoredZIP.encode(entries).write(to: backup, options: .atomic)

        try Backup.restore(backup, into: store)
        let restored = try XCTUnwrap(store.library.trips.first?.documents.first)
        defer { try? LocalFiles.remove(restored.filename) }
        XCTAssertNotEqual(restored.filename, filename)
        XCTAssertEqual(try Data(contentsOf: LocalFiles.url(restored.filename)), bytes)
    }
}
