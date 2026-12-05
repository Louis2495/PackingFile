import Foundation
import UserNotifications

#if DEBUG
import CoreLocation
import Combine

enum ForecastService {
    private struct Places: Decodable {
        struct Place: Decodable { var name: String; var country: String?; var latitude: Double; var longitude: Double }
        var results: [Place]?
    }

    private struct Response: Decodable {
        struct Daily: Decodable {
            var time: [String]
            var temperature_2m_max: [Double?]
            var temperature_2m_min: [Double?]
            var precipitation_probability_max: [Double?]
            var snowfall_sum: [Double?]
            var wind_speed_10m_max: [Double?]
            var uv_index_max: [Double?]
            var weather_code: [Int?]
        }
        var daily: Daily
    }

    private static func request<T: Decodable>(_ type: T.Type, host: String, path: String, query: [String: String]) async throws -> T {
        var url = URLComponents()
        url.scheme = "https"; url.host = host; url.path = path
        url.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let endpoint = url.url else { throw TravelError.invalidResponse }
        let (data, response) = try await URLSession.shared.data(from: endpoint)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw TravelError.invalidResponse }
        return try JSONDecoder().decode(type, from: data)
    }

    static func forecast(_ trip: Trip, coordinate: CLLocationCoordinate2D? = nil) async throws -> (String, [WeatherDay]) {
        let today = Calendar.current.startOfDay(for: Date())
        guard let horizon = Calendar.current.date(byAdding: .day, value: 15, to: today),
              trip.departure <= horizon, trip.returning >= today else { return (trip.destination, []) }
        let location: CLLocationCoordinate2D
        let place: String
        if let coordinate = coordinate { location = coordinate; place = "Current location" }
        else {
            let matches = try await request(Places.self, host: "geocoding-api.open-meteo.com", path: "/v1/search", query: ["name": trip.city, "count": "10"])
            let match = trip.country.isEmpty ? matches.results?.first : matches.results?.first(where: { $0.country?.localizedCaseInsensitiveCompare(trip.country) == .orderedSame })
            guard let result = match else { throw TravelError.noLocation }
            location = CLLocationCoordinate2D(latitude: result.latitude, longitude: result.longitude)
            place = [Optional(result.name), result.country].compactMap { $0 }.joined(separator: ", ")
        }
        let response = try await request(Response.self, host: "api.open-meteo.com", path: "/v1/forecast", query: [
            "latitude": String(location.latitude), "longitude": String(location.longitude),
            "forecast_days": "16", "timezone": "auto",
            "daily": "temperature_2m_max,temperature_2m_min,precipitation_probability_max,snowfall_sum,wind_speed_10m_max,uv_index_max,weather_code"
        ])
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let start = formatter.string(from: trip.departure)
        let end = formatter.string(from: trip.returning)
        let day = response.daily
        let forecast = day.time.indices.compactMap { index -> WeatherDay? in
            let date = day.time[index]
            guard (start...end).contains(date), let high = day.temperature_2m_max.at(index),
                  let low = day.temperature_2m_min.at(index), let rain = day.precipitation_probability_max.at(index),
                  let snow = day.snowfall_sum.at(index), let wind = day.wind_speed_10m_max.at(index),
                  let uv = day.uv_index_max.at(index), let code = day.weather_code.at(index) else { return nil }
            return WeatherDay(date: date, high: high, low: low, rain: rain, snow: snow, wind: wind, uv: uv, code: code)
        }
        return (place, forecast)
    }
}

private extension Array {
    func at<T>(_ index: Int) -> T? where Element == T? { indices.contains(index) ? self[index] : nil }
}

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var completion: ((CLLocationCoordinate2D?) -> Void)?
    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyKilometer }

    func request(_ completion: @escaping (CLLocationCoordinate2D?) -> Void) {
        self.completion = completion
        handleAuthorization()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { handleAuthorization() }
    private func handleAuthorization() {
        guard completion != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
        default: finish(nil)
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { finish(locations.last?.coordinate) }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(nil) }
    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        let callback = completion
        completion = nil
        callback?(coordinate)
    }
}

#endif

enum ReminderService {
    static func schedule(_ reminder: Reminder, trip: String) async throws {
        guard reminder.repeatDaily || reminder.date > Date() else { throw TravelError.expiredReminder }
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .badge, .sound]) else { throw TravelError.permission }
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = trip
        content.sound = .default
        let fields: Set<Calendar.Component> = reminder.repeatDaily ? [.hour, .minute] : [.year, .month, .day, .hour, .minute, .second]
        let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(fields, from: reminder.date), repeats: reminder.repeatDaily)
        try await center.add(UNNotificationRequest(identifier: reminder.id.uuidString, content: content, trigger: trigger))
    }

    static func cancel(_ ids: [UUID]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids.map(\.uuidString))
    }

    #if DEBUG
    static func weatherChanged(trip: String) async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = "Review your packing list"
        content.body = "The forecast for \(trip) changed."
        try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
    #endif
}
