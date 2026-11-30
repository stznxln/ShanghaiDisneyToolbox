import Foundation
import SwiftUI

/// Annual passes — fully optional. Trips made on day tickets never need
/// a pass; a pass is just something you can add, track entries against,
/// and optionally link to a trip.
final class PassStore: ObservableObject {
    @Published private(set) var passes: [AnnualPass] = []
    @Published private(set) var visits: [PassVisit] = []

    private let passesKey = "shanghaiDisneyQueue.passes"
    private let visitsKey = "shanghaiDisneyQueue.passVisits"
    private let defaults = UserDefaults.standard

    init() {
        load()
    }

    // MARK: - Passes

    func addPass(_ pass: AnnualPass) {
        passes.append(pass)
        passes.sort { $0.startDate < $1.startDate }
        savePasses()
    }

    func updatePass(_ pass: AnnualPass) {
        guard let index = passes.firstIndex(where: { $0.id == pass.id }) else { return }
        passes[index] = pass
        passes.sort { $0.startDate < $1.startDate }
        savePasses()
    }

    /// Deleting a pass also deletes all its recorded entries.
    func deletePass(_ pass: AnnualPass) {
        passes.removeAll { $0.id == pass.id }
        visits.removeAll { $0.passId == pass.id }
        savePasses()
        saveVisits()
    }

    func pass(for id: UUID?) -> AnnualPass? {
        guard let id else { return nil }
        return passes.first { $0.id == id }
    }

    // MARK: - iCloud sync

    /// Replaces or inserts a pass received from iCloud, together with its
    /// recorded entries (which sync inside the pass record as JSON).
    func syncUpsert(_ pass: AnnualPass, visits newVisits: [PassVisit]) {
        if let index = passes.firstIndex(where: { $0.id == pass.id }) {
            passes[index] = pass
        } else {
            passes.append(pass)
        }
        passes.sort { $0.startDate < $1.startDate }
        visits.removeAll { $0.passId == pass.id }
        visits.append(contentsOf: newVisits)
        visits.sort { $0.date > $1.date }
        savePasses()
        saveVisits()
    }

    func syncDelete(id: UUID) {
        guard let pass = passes.first(where: { $0.id == id }) else { return }
        deletePass(pass)
    }

    // MARK: - Visits (entries)

    func visits(for pass: AnnualPass) -> [PassVisit] {
        visits.filter { $0.passId == pass.id }.sorted { $0.date > $1.date }
    }

    func visitCount(for pass: AnnualPass) -> Int {
        visits(for: pass).count
    }

    /// Adds an entry. The same pass on the same calendar day is recorded
    /// only once — a second tap on the same day is ignored.
    @discardableResult
    func addVisit(passId: UUID, date: Date = Date(), note: String = "") -> Bool {
        let calendar = Calendar.current
        let isDuplicate = visits.contains {
            $0.passId == passId && calendar.isDate($0.date, inSameDayAs: date)
        }
        guard !isDuplicate else { return false }
        visits.append(PassVisit(passId: passId, date: date, note: note))
        visits.sort { $0.date > $1.date }
        saveVisits()
        return true
    }

    func deleteVisit(_ visit: PassVisit) {
        visits.removeAll { $0.id == visit.id }
        saveVisits()
    }

    // MARK: - Derived values

    /// Days of validity left, 0 once expired.
    func daysRemaining(for pass: AnnualPass) -> Int {
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: pass.endDate)
        ).day ?? 0
        return max(0, days)
    }

    func isExpired(_ pass: AnnualPass) -> Bool {
        pass.endDate < Calendar.current.startOfDay(for: Date())
    }

    /// Average cost per entry so far (price / entries, min 1 entry).
    func averageCostPerVisit(for pass: AnnualPass) -> Double {
        pass.price / Double(max(1, visitCount(for: pass)))
    }

    /// Entry value so far vs. pass price, using the reference ¥475 day
    /// ticket. Returns (valueSoFar, hasBrokenEven).
    func payback(for pass: AnnualPass) -> (value: Double, brokenEven: Bool) {
        let value = Double(visitCount(for: pass)) * PassTypePreset.referenceDayTicketPrice
        return (value, value >= pass.price)
    }

    // MARK: - Persistence

    private func savePasses() {
        guard let data = try? JSONEncoder().encode(passes) else { return }
        defaults.set(data, forKey: passesKey)
        CloudSyncManager.shared.markDirty()
    }

    private func saveVisits() {
        guard let data = try? JSONEncoder().encode(visits) else { return }
        defaults.set(data, forKey: visitsKey)
        CloudSyncManager.shared.markDirty()
    }

    private func load() {
        if let data = defaults.data(forKey: passesKey),
           let decoded = try? JSONDecoder().decode([AnnualPass].self, from: data) {
            passes = decoded.sorted { $0.startDate < $1.startDate }
        }
        if let data = defaults.data(forKey: visitsKey),
           let decoded = try? JSONDecoder().decode([PassVisit].self, from: data) {
            visits = decoded.sorted { $0.date > $1.date }
        }
    }
}
