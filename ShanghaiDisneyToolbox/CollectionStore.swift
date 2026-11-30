import Foundation
import SwiftUI

/// Check-in collection: one record per attraction PER TRIP (18 per trip).
/// Re-checking in updates the existing record for the current trip;
/// deleting a check-in also deletes its photo file.
/// Check-ins created before multi-trip support have tripId == nil and are
/// migrated to the default first trip on first appear (see migrateUnassigned).
final class CollectionStore: ObservableObject {
    @Published private(set) var checkins: [Checkin] = []

    /// Set by ContentView from TripStore.currentTripId. New check-ins are
    /// stamped with it.
    var currentTripId: UUID?

    private let checkinsKey = "shanghaiDisneyQueue.checkins"
    private let checkinsFilename = "checkins.json"
    private let defaults = UserDefaults.standard
    private let photoFolder = "CheckinPhotos"
    private var folderObserver: NSObjectProtocol?

    init() {
        folderObserver = NotificationCenter.default.addObserver(
            forName: DataFolderManager.folderDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in self?.reload() }
        load()
    }

    deinit {
        if let folderObserver {
            NotificationCenter.default.removeObserver(folderObserver)
        }
    }

    var totalCount: Int { AttractionData.all.count }

    /// Check-ins for the given trip. Legacy check-ins with tripId == nil are
    /// included for the current trip until migrateUnassigned runs.
    func checkins(for tripId: UUID?) -> [Checkin] {
        checkins.filter { $0.tripId == tripId || $0.tripId == nil }
    }

    func collectedCount(for tripId: UUID?) -> Int {
        checkins(for: tripId).count
    }

    func progress(for tripId: UUID?) -> Double {
        guard totalCount > 0 else { return 0 }
        return Double(collectedCount(for: tripId)) / Double(totalCount)
    }

    /// Convenience accessors for the current trip (currentTripId is set by
    /// ContentView). Views that must re-render on a trip switch should use
    /// the explicit `for:` variants with tripStore.currentTripId instead.
    var collectedCount: Int { collectedCount(for: currentTripId) }

    var progress: Double { progress(for: currentTripId) }

    func isCollected(_ attractionName: String, for tripId: UUID?) -> Bool {
        checkins(for: tripId).contains { $0.attractionName == attractionName }
    }

    func isCollected(_ attractionName: String) -> Bool {
        isCollected(attractionName, for: currentTripId)
    }

    func checkin(for attractionName: String, tripId: UUID?) -> Checkin? {
        checkins(for: tripId).first { $0.attractionName == attractionName }
    }

    func checkin(for attractionName: String) -> Checkin? {
        checkin(for: attractionName, tripId: currentTripId)
    }

    /// Upsert by (trip, attractionName). When updating an existing check-in,
    /// an empty note / nil photoFilename keeps the previously saved values,
    /// so an automatic check-in (e.g. after finishing a queue) never
    /// wipes a photo or note the user added by hand. A legacy unassigned
    /// check-in for the same attraction is adopted into the current trip.
    func checkin(
        attraction: Attraction,
        date: Date = Date(),
        note: String = "",
        photoFilename: String? = nil
    ) {
        let index = checkins.firstIndex(where: { $0.attractionName == attraction.name && $0.tripId == currentTripId })
            ?? checkins.firstIndex(where: { $0.attractionName == attraction.name && $0.tripId == nil })
        if let index {
            var existing = checkins[index]
            existing.date = date
            existing.tripId = currentTripId
            if !note.isEmpty { existing.note = note }
            if let photoFilename { existing.photoFilename = photoFilename }
            checkins[index] = existing
        } else {
            checkins.append(Checkin(
                attractionName: attraction.name,
                land: attraction.land,
                date: date,
                note: note,
                photoFilename: photoFilename,
                tripId: currentTripId
            ))
        }
        save()
    }

    func removeCheckin(_ attractionName: String, for tripId: UUID?) {
        guard let index = checkins.firstIndex(where: { $0.attractionName == attractionName && $0.tripId == tripId })
            ?? checkins.firstIndex(where: { $0.attractionName == attractionName && $0.tripId == nil }) else { return }
        ImageStore.delete(folder: photoFolder, filename: checkins[index].photoFilename)
        checkins.remove(at: index)
        save()
    }

    func removeCheckin(_ attractionName: String) {
        removeCheckin(attractionName, for: currentTripId)
    }

    func checkins(in land: String, for tripId: UUID?) -> [Checkin] {
        checkins(for: tripId).filter { $0.land == land }
    }

    /// One-time migration: give every unassigned check-in the current
    /// trip's id. Idempotent — after it runs there are no nil tripIds left.
    func migrateUnassigned(to tripId: UUID?) {
        guard let tripId else { return }
        var changed = false
        for index in checkins.indices where checkins[index].tripId == nil {
            checkins[index].tripId = tripId
            changed = true
        }
        if changed { save() }
    }

    /// Removes all check-ins of a deleted trip (their photos are deleted too).
    func deleteCheckins(for tripId: UUID) {
        for checkin in checkins where checkin.tripId == tripId {
            ImageStore.delete(folder: photoFolder, filename: checkin.photoFilename)
        }
        checkins.removeAll { $0.tripId == tripId }
        save()
    }

    // MARK: - Persistence (JSON files in the data folder)

    private func save() {
        guard let data = try? JSONEncoder().encode(checkins) else { return }
        try? data.write(to: DataFolderManager.shared.fileURL(checkinsFilename), options: .atomic)
    }

    private func load() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(checkinsFilename)),
           let decoded = try? JSONDecoder().decode([Checkin].self, from: data) {
            checkins = decoded
            return
        }
        // Legacy: check-ins still in UserDefaults. Migrate once, then drop.
        if let data = defaults.data(forKey: checkinsKey),
           let decoded = try? JSONDecoder().decode([Checkin].self, from: data) {
            checkins = decoded
            save()
            defaults.removeObject(forKey: checkinsKey)
        }
    }

    /// Re-reads check-ins from the data folder. No-op if the file is
    /// missing — the in-memory data stays.
    func reload() {
        guard let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(checkinsFilename)),
              let decoded = try? JSONDecoder().decode([Checkin].self, from: data) else { return }
        checkins = decoded
    }
}
