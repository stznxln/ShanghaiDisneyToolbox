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
    private let passesFilename = "passes.json"
    private let visitsFilename = "passVisits.json"
    private let defaults = UserDefaults.standard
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
        try? data.write(to: DataFolderManager.shared.fileURL(passesFilename), options: .atomic)
    }

    private func saveVisits() {
        guard let data = try? JSONEncoder().encode(visits) else { return }
        try? data.write(to: DataFolderManager.shared.fileURL(visitsFilename), options: .atomic)
    }

    private func load() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(passesFilename)),
           let decoded = try? JSONDecoder().decode([AnnualPass].self, from: data) {
            passes = decoded.sorted { $0.startDate < $1.startDate }
        } else if let data = defaults.data(forKey: passesKey),
                  let decoded = try? JSONDecoder().decode([AnnualPass].self, from: data) {
            // Legacy: passes still in UserDefaults. Migrate once, then drop.
            passes = decoded.sorted { $0.startDate < $1.startDate }
            savePasses()
            defaults.removeObject(forKey: passesKey)
        }
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(visitsFilename)),
           let decoded = try? JSONDecoder().decode([PassVisit].self, from: data) {
            visits = decoded.sorted { $0.date > $1.date }
        } else if let data = defaults.data(forKey: visitsKey),
                  let decoded = try? JSONDecoder().decode([PassVisit].self, from: data) {
            visits = decoded.sorted { $0.date > $1.date }
            saveVisits()
            defaults.removeObject(forKey: visitsKey)
        }
    }

    /// Re-reads passes + visits from the data folder. A file that is
    /// missing leaves that list untouched.
    func reload() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(passesFilename)),
           let decoded = try? JSONDecoder().decode([AnnualPass].self, from: data) {
            passes = decoded.sorted { $0.startDate < $1.startDate }
        }
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(visitsFilename)),
           let decoded = try? JSONDecoder().decode([PassVisit].self, from: data) {
            visits = decoded.sorted { $0.date > $1.date }
        }
    }
}
