import Foundation
import SwiftUI

/// Multi-trip support: the app used to assume a single trip (one tripDate,
/// one plan, one budget). Now trips are first-class: each trip has its own
/// dates, ticket kind, linked annual pass and budget, and the plan,
/// expenses, queue records and check-ins are scoped to the current trip.
final class TripStore: ObservableObject {
    @Published private(set) var trips: [Trip] = []
    @Published var currentTripId: UUID? {
        didSet { saveCurrentTripId() }
    }

    private let tripsKey = "shanghaiDisneyQueue.trips"
    private let currentTripIdKey = "shanghaiDisneyQueue.currentTripId"
    private let tripsFilename = "trips.json"
    private let defaults = UserDefaults.standard
    private var folderObserver: NSObjectProtocol?

    var currentTrip: Trip? {
        trips.first { $0.id == currentTripId } ?? trips.first
    }

    /// Days until the current trip starts, nil when the date is past.
    var daysUntilTrip: Int? {
        guard let start = currentTrip?.startDate else { return nil }
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: start)
        ).day
        guard let days, days >= 0 else { return nil }
        return days
    }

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

    // MARK: - CRUD

    func addTrip(_ trip: Trip) {
        trips.append(trip)
        trips.sort { $0.startDate < $1.startDate }
        currentTripId = trip.id
        saveTrips()
    }

    func updateTrip(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        trips[index] = trip
        trips.sort { $0.startDate < $1.startDate }
        saveTrips()
    }

    /// The last trip cannot be deleted — there must always be a current trip.
    @discardableResult
    func deleteTrip(_ trip: Trip) -> Bool {
        guard trips.count > 1 else { return false }
        trips.removeAll { $0.id == trip.id }
        if currentTripId == trip.id {
            currentTripId = trips.first?.id
        }
        saveTrips()
        return true
    }

    func setCurrentTrip(_ trip: Trip) {
        guard trips.contains(where: { $0.id == trip.id }) else { return }
        currentTripId = trip.id
    }

    // MARK: - Persistence + one-time migration

    private func saveTrips() {
        guard let data = try? JSONEncoder().encode(trips) else { return }
        try? data.write(to: DataFolderManager.shared.fileURL(tripsFilename), options: .atomic)
    }

    private func saveCurrentTripId() {
        if let currentTripId,
           let data = try? JSONEncoder().encode(currentTripId) {
            defaults.set(data, forKey: currentTripIdKey)
        } else {
            defaults.removeObject(forKey: currentTripIdKey)
        }
    }

    private func load() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(tripsFilename)),
           let decoded = try? JSONDecoder().decode([Trip].self, from: data),
           !decoded.isEmpty {
            trips = decoded.sorted { $0.startDate < $1.startDate }
            loadCurrentTripId()
            return
        }
        // Legacy: trips still in UserDefaults (before the data-folder
        // move). Migrate them to the file once, then drop the old key.
        if let data = defaults.data(forKey: tripsKey),
           let decoded = try? JSONDecoder().decode([Trip].self, from: data),
           !decoded.isEmpty {
            trips = decoded.sorted { $0.startDate < $1.startDate }
            saveTrips()
            defaults.removeObject(forKey: tripsKey)
            loadCurrentTripId()
            return
        }
        // First run after the multi-trip upgrade (or a fresh install):
        // create one default trip from the old single-trip data, so nothing
        // the user already entered is lost. Runs only when no trips exist.
        let oldTripDate = defaults.object(forKey: "shanghaiDisneyQueue.plan.tripDate") as? Date
        let oldBudget: Double = defaults.object(forKey: "shanghaiDisneyQueue.budget") != nil
            ? defaults.double(forKey: "shanghaiDisneyQueue.budget")
            : 2000
        let startDate = oldTripDate ?? Date()
        let defaultTrip = Trip(
            name: "我的第一次出行",
            startDate: startDate,
            endDate: startDate,
            ticketKind: .dayTicket,
            budget: oldBudget
        )
        trips = [defaultTrip]
        currentTripId = defaultTrip.id
        saveTrips()
        saveCurrentTripId()
    }

    /// Restores the per-device current-trip selection from UserDefaults.
    /// The selection is per device and never syncs via the folder.
    private func loadCurrentTripId() {
        if let data = defaults.data(forKey: currentTripIdKey),
           let savedId = try? JSONDecoder().decode(UUID.self, from: data),
           trips.contains(where: { $0.id == savedId }) {
            currentTripId = savedId
        } else {
            currentTripId = trips.first?.id
        }
    }

    /// Re-reads trips from the data folder (e.g. after the folder was
    /// switched, or files synced in from another device). Never creates
    /// a default trip: if the file is missing, the in-memory data stays.
    func reload() {
        guard let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(tripsFilename)),
              let decoded = try? JSONDecoder().decode([Trip].self, from: data),
              !decoded.isEmpty else { return }
        trips = decoded.sorted { $0.startDate < $1.startDate }
        loadCurrentTripId()
    }
}
