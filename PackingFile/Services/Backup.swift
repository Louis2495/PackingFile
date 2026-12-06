import Foundation

enum Backup {
    private struct Manifest: Codable {
        var version = 1
        var library: Library
    }

    @MainActor
    static func export(_ library: Library) throws -> URL {
        var files = ["library.json": try JSONEncoder().encode(Manifest(library: library))]
        for trip in library.trips {
            let attachments = trip.documents.map(\.filename) + [trip.photo].compactMap { $0 }
            for name in attachments { files["media/" + name] = try Data(contentsOf: LocalFiles.url(name)) }
        }
        return try LocalFiles.export(StoredZIP.encode(files), name: "PackingFile Backup.zip")
    }

    @MainActor
    static func restore(_ source: URL, into store: TripStore) throws {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= StoredZIP.maximumSize else { throw TravelError.invalidArchive }
        let files = try StoredZIP.decode(Data(contentsOf: source, options: .mappedIfSafe))
        guard let json = files["library.json"] else { throw TravelError.invalidArchive }
        let manifest = try JSONDecoder().decode(Manifest.self, from: json)
        guard manifest.version == 1 else { throw TravelError.invalidArchive }
        var next = manifest.library
        var allocated: [String] = []
        let trips = next.trips
        guard unique(trips.map(\.id)),
              unique(trips.flatMap { $0.items.map(\.id) }), unique(trips.flatMap { $0.documents.map(\.id) }),
              unique(trips.flatMap { $0.reminders.map(\.id) } + next.personalReminders.map(\.id)), unique(trips.flatMap { $0.bags.map(\.id) }),
              trips.allSatisfy({ trip in
                  trip.departure <= trip.returning && (1...100).contains(trip.party)
                      && trip.items.allSatisfy { $0.quantity > 0 && $0.packed >= 0 && $0.packed <= $0.quantity }
              }) else { throw TravelError.invalidArchive }
        func install(_ name: String) throws -> String {
            _ = try LocalFiles.url(name)
            guard let data = files["media/" + name] else { throw TravelError.invalidArchive }
            let new = try LocalFiles.save(data, extension: (name as NSString).pathExtension)
            allocated.append(new)
            return new
        }
        do {
            for i in next.trips.indices {
                if let photo = next.trips[i].photo { next.trips[i].photo = try install(photo) }
                for j in next.trips[i].documents.indices {
                    let name = next.trips[i].documents[j].filename
                    next.trips[i].documents[j].filename = try install(name)
                }
            }
            let old = store.library
            guard store.replace(next) else { throw CocoaError(.fileWriteUnknown) }
            ReminderService.cancel(old.trips.flatMap { $0.reminders.map(\.id) } + old.personalReminders.map(\.id))
            for trip in old.trips {
                for name in trip.documents.map(\.filename) + [trip.photo].compactMap({ $0 }) { try? LocalFiles.remove(name) }
            }
            Task {
                var failed = false
                for trip in next.trips {
                    for reminder in trip.reminders where reminder.repeatDaily || reminder.date > Date() {
                        do { try await ReminderService.schedule(reminder, trip: trip.name) }
                        catch { failed = true }
                    }
                }
                for reminder in next.personalReminders where reminder.repeatDaily || reminder.date > Date() {
                    do { try await ReminderService.schedule(reminder) }
                    catch { failed = true }
                }
                if failed { store.error = "Backup restored. Some notification alerts could not be scheduled." }
            }
        } catch {
            for name in allocated { try? LocalFiles.remove(name) }
            throw error
        }
    }

    private static func unique<T: Hashable>(_ values: [T]) -> Bool { Set(values).count == values.count }
}
