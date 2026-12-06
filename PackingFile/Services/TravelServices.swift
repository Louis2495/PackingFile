import CoreLocation
import Foundation
import UserNotifications
import WeatherKit

enum ForecastService {
    struct Result {
        let days: [WeatherDay]
        let attribution: ForecastAttribution
    }

    static func forecast(_ trip: Trip, destination: Destination) async throws -> Result? {
        let tripDates = dayFormatter(timeZone: .current)
        let start = tripDates.string(from: trip.departure)
        let end = tripDates.string(from: trip.returning)
        guard start <= end, let zone = TimeZone(identifier: destination.timeZone) else { return nil }
        let destinationDates = dayFormatter(timeZone: zone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = Date()
        let today = destinationDates.string(from: now)
        guard let horizon = calendar.date(byAdding: .day, value: 9, to: now),
              start <= destinationDates.string(from: horizon), end >= today else { return nil }

        let service = WeatherService.shared
        let location = CLLocation(latitude: destination.latitude, longitude: destination.longitude)
        let forecast = try await service.weather(for: location, including: .daily)
        let days = forecast.forecast.compactMap { day -> WeatherDay? in
            let date = destinationDates.string(from: day.date)
            guard date >= max(today, start), date <= end else { return nil }
            return WeatherDay(date: date,
                              high: day.highTemperature.converted(to: .celsius).value,
                              low: day.lowTemperature.converted(to: .celsius).value,
                              rain: day.precipitationChance * 100,
                              snow: day.snowfallAmount.converted(to: .centimeters).value,
                              wind: day.wind.speed.converted(to: .kilometersPerHour).value,
                              uv: Double(day.uvIndex.value), code: 0,
                              symbol: day.symbolName, conditionName: day.condition.description)
        }.sorted { $0.date < $1.date }
        guard !days.isEmpty else { return nil }
        let attribution = try await service.attribution
        return Result(days: days, attribution: ForecastAttribution(
            legalPage: attribution.legalPageURL,
            lightMark: attribution.combinedMarkLightURL,
            darkMark: attribution.combinedMarkDarkURL
        ))
    }

    private static func dayFormatter(timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
}

enum ReminderService {
    static func authorize(request: Bool) async throws -> Bool {
        let center = UNUserNotificationCenter.current()
        if request { return try await center.requestAuthorization(options: [.alert, .badge, .sound]) }
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    static func schedule(_ reminder: Reminder, trip: String? = nil) async throws {
        guard reminder.repeatDaily || reminder.date > Date() else { return }
        try Task.checkCancellation()
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        if let trip = trip { content.body = trip }
        content.sound = .default
        let fields: Set<Calendar.Component> = reminder.repeatDaily ? [.hour, .minute] : [.year, .month, .day, .hour, .minute, .second]
        let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(fields, from: reminder.date), repeats: reminder.repeatDaily)
        try await center.add(UNNotificationRequest(identifier: reminder.id.uuidString, content: content, trigger: trigger))
    }

    static func removeObsoleteRequests(keeping ids: Set<String>) async throws {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        try Task.checkCancellation()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { !ids.contains($0) })
    }

    static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func cancel(_ ids: [UUID]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids.map(\.uuidString))
    }
}
