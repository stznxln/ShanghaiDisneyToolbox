import Foundation
import SwiftUI

/// Check-in collection: one record per attraction (18 total).
/// Re-checking in updates the existing record; deleting a check-in also
/// deletes its photo file.
final class CollectionStore: ObservableObject {
    @Published private(set) var checkins: [Checkin] = []

    private let checkinsKey = "shanghaiDisneyQueue.checkins"
    private let defaults = UserDefaults.standard
    private let photoFolder = "CheckinPhotos"

    var totalCount: Int { AttractionData.all.count }

    var collectedCount: Int { checkins.count }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(collectedCount) / Double(totalCount)
    }

    init() {
        load()
    }

    func isCollected(_ attractionName: String) -> Bool {
        checkins.contains { $0.attractionName == attractionName }
    }

    func checkin(for attractionName: String) -> Checkin? {
        checkins.first { $0.attractionName == attractionName }
    }

    /// Upsert by attractionName. When updating an existing check-in, an
    /// empty note / nil photoFilename keeps the previously saved values,
    /// so an automatic check-in (e.g. after finishing a queue) never
    /// wipes a photo or note the user added by hand.
    func checkin(
        attraction: Attraction,
        date: Date = Date(),
        note: String = "",
        photoFilename: String? = nil
    ) {
        if let index = checkins.firstIndex(where: { $0.attractionName == attraction.name }) {
            var existing = checkins[index]
            existing.date = date
            if !note.isEmpty { existing.note = note }
            if let photoFilename { existing.photoFilename = photoFilename }
            checkins[index] = existing
        } else {
            checkins.append(Checkin(
                attractionName: attraction.name,
                land: attraction.land,
                date: date,
                note: note,
                photoFilename: photoFilename
            ))
        }
        save()
    }

    func removeCheckin(_ attractionName: String) {
        guard let index = checkins.firstIndex(where: { $0.attractionName == attractionName }) else { return }
        ImageStore.delete(folder: photoFolder, filename: checkins[index].photoFilename)
        checkins.remove(at: index)
        save()
    }

    func checkins(in land: String) -> [Checkin] {
        checkins.filter { $0.land == land }
    }

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func save() {
        guard let data = try? JSONEncoder().encode(checkins) else { return }
        defaults.set(data, forKey: checkinsKey)
    }

    private func load() {
        guard let data = defaults.data(forKey: checkinsKey),
              let decoded = try? JSONDecoder().decode([Checkin].self, from: data) else { return }
        checkins = decoded
    }
}
