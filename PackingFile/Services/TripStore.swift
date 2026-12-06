import CoreData
import Foundation
import SwiftUI

struct Library: Codable {
    var trips: [Trip] = []
    var profile = Profile()

    var personalReminders: [Reminder] {
        get { profile.personalReminders ?? [] }
        set { profile.personalReminders = newValue }
    }
}

@MainActor
final class TripStore: ObservableObject {
    @Published private(set) var library = Library()
    @Published var error: String?
    private let container: NSPersistentContainer
    private var ready = false
    private var notificationUpdate: Task<Void, Never>?

    init(memory: Bool = false, url: URL? = nil) {
        container = NSPersistentContainer(name: "PackingFile", managedObjectModel: Self.model())
        let description = NSPersistentStoreDescription(url: url ?? NSPersistentContainer.defaultDirectoryURL().appendingPathComponent("PackingFile.sqlite"))
        if memory { description.type = NSInMemoryStoreType }
        container.persistentStoreDescriptions = [description]
        do {
            if !memory, let storeURL = description.url {
                try FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            }
            var loadError: Error?
            container.loadPersistentStores { _, error in loadError = error }
            if let loadError = loadError { throw loadError }
            library = try read()
            ready = true
        } catch { self.error = "Could not open your trips. \(error.localizedDescription)" }
    }

    nonisolated private static func model() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        let names = ["Trip", "PackingItem", "Reminder", "Luggage", "TravelDocument", "PackingTemplate", "PersonalPackingProfile"]
        for name in names {
            let entity = NSEntityDescription()
            entity.name = name
            entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
            let id = NSAttributeDescription()
            id.name = "id"
            id.attributeType = .UUIDAttributeType
            let payload = NSAttributeDescription()
            payload.name = "payload"
            payload.attributeType = .binaryDataAttributeType
            let position = NSAttributeDescription()
            position.name = "position"
            position.attributeType = .integer64AttributeType
            position.defaultValue = 0
            entity.properties = [id, payload, position]
            entity.uniquenessConstraints = [["id"]]
            model.entities.append(entity)
        }
        let trip = model.entitiesByName["Trip"]!
        for name in ["PackingItem", "Reminder", "Luggage", "TravelDocument"] {
            let child = model.entitiesByName[name]!
            let children = NSRelationshipDescription()
            children.name = name + "Records"
            children.destinationEntity = child
            children.maxCount = 0
            children.isOptional = true
            children.deleteRule = .cascadeDeleteRule
            let parent = NSRelationshipDescription()
            parent.name = "trip"
            parent.destinationEntity = trip
            parent.maxCount = 1
            parent.minCount = 1
            parent.isOptional = false
            parent.inverseRelationship = children
            children.inverseRelationship = parent
            child.properties.append(parent)
            trip.properties.append(children)
        }
        return model
    }

    private static let profileID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private var context: NSManagedObjectContext { container.viewContext }

    private func fetch(_ name: String) throws -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: name)
        request.sortDescriptors = [NSSortDescriptor(key: "position", ascending: true)]
        return try context.fetch(request)
    }

    private func decode<T: Decodable>(_ type: T.Type, _ object: NSManagedObject) throws -> T {
        guard let data = object.value(forKey: "payload") as? Data else { throw CocoaError(.fileReadCorruptFile) }
        return try JSONDecoder().decode(type, from: data)
    }

    private func children<T: Decodable>(_ name: String, _ type: T.Type, _ object: NSManagedObject) throws -> [T] {
        let records = object.value(forKey: name + "Records") as? Set<NSManagedObject> ?? []
        return try records.sorted { ($0.value(forKey: "position") as? Int ?? 0) < ($1.value(forKey: "position") as? Int ?? 0) }.map { try decode(type, $0) }
    }

    private func read() throws -> Library {
        let trips = try fetch("Trip").map { record in
            var trip = try decode(Trip.self, record)
            trip.items = try children("PackingItem", PackingItem.self, record)
            trip.bags = try children("Luggage", Bag.self, record)
            trip.documents = try children("TravelDocument", TravelDocument.self, record)
            trip.reminders = try children("Reminder", Reminder.self, record)
            return trip
        }
        let profile = try fetch("PersonalPackingProfile").first.map { try decode(Profile.self, $0) } ?? Profile()
        return Library(trips: trips, profile: profile)
    }

    @discardableResult
    func replace(_ next: Library) -> Bool {
        guard ready else {
            error = "Your database is unavailable. Changes could not be saved."
            return false
        }
        do {
            // Retain the old entity in the model for store compatibility. Leave its existing records alone.
            let names = container.managedObjectModel.entities.compactMap(\.name).filter { $0 != "PackingTemplate" }
            let existing = try Dictionary(uniqueKeysWithValues: names.map { name in
                (name, try Dictionary(uniqueKeysWithValues: fetch(name).compactMap { record in
                    (record.value(forKey: "id") as? UUID).map { ($0, record) }
                }))
            })
            var pending = existing
            func put<T: Encodable>(_ name: String, _ value: T, id: UUID, index: Int = 0, parent: NSManagedObject? = nil) throws -> NSManagedObject {
                let object = pending[name]?.removeValue(forKey: id) ?? NSEntityDescription.insertNewObject(forEntityName: name, into: context)
                object.setValue(id, forKey: "id")
                object.setValue(try JSONEncoder().encode(value), forKey: "payload")
                object.setValue(index, forKey: "position")
                if let parent = parent { object.setValue(parent, forKey: "trip") }
                return object
            }
            for (index, trip) in next.trips.enumerated() {
                var details = trip
                details.items = []; details.bags = []; details.reminders = []; details.documents = []
                let parent = try put("Trip", details, id: trip.id, index: index)
                for (i, item) in trip.items.enumerated() { _ = try put("PackingItem", item, id: item.id, index: i, parent: parent) }
                for (i, bag) in trip.bags.enumerated() { _ = try put("Luggage", bag, id: bag.id, index: i, parent: parent) }
                for (i, reminder) in trip.reminders.enumerated() { _ = try put("Reminder", reminder, id: reminder.id, index: i, parent: parent) }
                for (i, document) in trip.documents.enumerated() { _ = try put("TravelDocument", document, id: document.id, index: i, parent: parent) }
            }
            _ = try put("PersonalPackingProfile", next.profile, id: Self.profileID)
            for records in pending.values { for object in records.values { context.delete(object) } }
            try context.save()
            library = next
            return true
        } catch {
            context.rollback()
            self.error = "Your changes could not be saved. \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func save(_ trip: Trip) -> Bool {
        var next = library
        if let index = next.trips.firstIndex(where: { $0.id == trip.id }) { next.trips[index] = trip }
        else { next.trips.append(trip) }
        return replace(next)
    }

    @discardableResult
    func change(_ id: UUID, _ change: (inout Trip) -> Void) -> Bool {
        guard var trip = library.trips.first(where: { $0.id == id }) else { return false }
        change(&trip)
        return save(trip)
    }

    func delete(_ trip: Trip) {
        var next = library
        next.trips.removeAll { $0.id == trip.id }
        if replace(next) {
            ReminderService.cancel(trip.reminders.map(\.id))
            refreshReminderNotifications()
            if let photo = trip.photo { try? LocalFiles.remove(photo) }
            for document in trip.documents { try? LocalFiles.remove(document.filename) }
        }
    }

    var reminderAlertsEnabled: Bool { library.profile.reminderAlertsEnabled ?? true }

    func setReminderAlerts(_ enabled: Bool) {
        var next = library
        next.profile.reminderAlertsEnabled = enabled
        guard replace(next) else { return }
        refreshReminderNotifications(requestPermission: enabled)
    }

    func refreshReminderNotifications(requestPermission: Bool = false) {
        guard ready else { return }
        let previous = notificationUpdate
        previous?.cancel()
        if !reminderAlertsEnabled { ReminderService.cancelAll() }
        notificationUpdate = Task { [weak self] in
            await previous?.value
            guard let self = self, !Task.isCancelled else { return }
            guard self.reminderAlertsEnabled else {
                ReminderService.cancelAll()
                return
            }
            do {
                let allowed = try await ReminderService.authorize(request: requestPermission)
                try Task.checkCancellation()
                guard allowed else {
                    if requestPermission { self.error = TravelError.permission.localizedDescription }
                    return
                }
                let personal = self.library.personalReminders.map { ($0, nil as String?) }
                let attached = self.library.trips.flatMap { trip in trip.reminders.map { ($0, Optional(trip.name)) } }
                let reminders = (personal + attached).filter { $0.0.repeatDaily || $0.0.date > Date() }
                try await ReminderService.removeObsoleteRequests(keeping: Set(reminders.map { $0.0.id.uuidString }))
                for (reminder, trip) in reminders {
                    try await ReminderService.schedule(reminder, trip: trip)
                }
            } catch is CancellationError {
                return
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }

    func mergeRecommendations(_ id: UUID) {
        let profile = library.profile
        change(id) { trip in
            let existing = Set((trip.items + trip.removed).map(\.key))
            trip.items += Recommendations.generate(for: trip, profile: profile).filter { !existing.contains($0.key) }
        }
    }
}
