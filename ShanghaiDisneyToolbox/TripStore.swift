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
    private let defaults = UserDefaults.standard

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
        load()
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

    // MARK: - iCloud sync

    /// Replaces or inserts a trip received from iCloud. Does NOT change
    /// the current trip (unlike addTrip — the other device's selection
    /// must not yank this device's view around).
    func syncUpsert(_ trip: Trip) {
        if let index = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[index] = trip
        } else {
            trips.append(trip)
        }
        trips.sort { $0.startDate < $1.startDate }
        saveTrips()
    }

    /// Deletes a trip received from iCloud. Refuses the last trip, like
    /// deleteTrip — there must always be a current trip.
    @discardableResult
    func syncDelete(id: UUID) -> Bool {
        guard let trip = trips.first(where: { $0.id == id }) else { return false }
        return deleteTrip(trip)
    }

    // MARK: - Persistence + one-time migration

    private func saveTrips() {
        guard let data = try? JSONEncoder().encode(trips) else { return }
        defaults.set(data, forKey: tripsKey)
        CloudSyncManager.shared.markDirty()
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
        if let data = defaults.data(forKey: tripsKey),
           let decoded = try? JSONDecoder().decode([Trip].self, from: data),
           !decoded.isEmpty {
            trips = decoded.sorted { $0.startDate < $1.startDate }
            if let data = defaults.data(forKey: currentTripIdKey),
               let savedId = try? JSONDecoder().decode(UUID.self, from: data),
               trips.contains(where: { $0.id == savedId }) {
                currentTripId = savedId
            } else {
                currentTripId = trips.first?.id
            }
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
}
