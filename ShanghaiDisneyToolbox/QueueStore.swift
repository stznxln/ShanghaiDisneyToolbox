import Foundation
import SwiftUI

final class QueueStore: ObservableObject {
    @Published private(set) var currentSession: QueueSession?
    @Published private(set) var records: [QueueRecord] = []
    /// Updated once per second while queueing, so list rows and the big timer refresh.
    @Published private(set) var now: Date = Date()
    /// Set by ContentView from TripStore.currentTripId. New records are
    /// stamped with it; legacy records with tripId == nil are migrated to
    /// the current trip on first appear (see migrateUnassigned).
    var currentTripId: UUID?

    private var timer: Timer?
    private let recordsKey = "shanghaiDisneyQueue.records"
    private let recordsFilename = "queueRecords.json"
    private let sessionKey = "shanghaiDisneyQueue.currentSession"
    private let defaults = UserDefaults.standard
    private var folderObserver: NSObjectProtocol?

    init() {
        folderObserver = NotificationCenter.default.addObserver(
            forName: DataFolderManager.folderDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in self?.reload() }
        load()
        if currentSession != nil {
            startTimer()
        }
    }

    deinit {
        if let folderObserver {
            NotificationCenter.default.removeObserver(folderObserver)
        }
    }

    // MARK: - Queueing

    var isQueueing: Bool { currentSession != nil }

    func isQueueing(_ attraction: Attraction) -> Bool {
        currentSession?.attraction == attraction
    }

    /// Elapsed seconds for the current session, derived from startDate so it
    /// survives an app restart (the session itself is persisted).
    var elapsed: TimeInterval {
        guard let session = currentSession else { return 0 }
        return max(0, now.timeIntervalSince(session.startDate))
    }

    func startQueue(for attraction: Attraction) {
        guard currentSession == nil else { return }
        currentSession = QueueSession(attraction: attraction, startDate: Date())
        now = Date()
        saveSession()
        startTimer()
    }

    @discardableResult
    func endQueue() -> QueueRecord? {
        guard let session = currentSession else { return nil }
        let endDate = Date()
        let record = QueueRecord(
            attractionName: session.attraction.name,
            land: session.attraction.land,
            startDate: session.startDate,
            endDate: endDate,
            duration: endDate.timeIntervalSince(session.startDate),
            tripId: currentTripId
        )
        records.insert(record, at: 0)
        records.sort { $0.startDate > $1.startDate }
        currentSession = nil
        stopTimer()
        saveRecords()
        saveSession()
        return record
    }

    // MARK: - Records

    func deleteRecord(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        saveRecords()
    }

    func deleteRecord(_ record: QueueRecord) {
        records.removeAll { $0.id == record.id }
        saveRecords()
    }

    func clearAllRecords() {
        records.removeAll()
        saveRecords()
    }

    /// Clears only the given (filtered) records, e.g. the current trip's.
    func clearRecords(_ recordsToClear: [QueueRecord]) {
        let ids = Set(recordsToClear.map(\.id))
        records.removeAll { ids.contains($0.id) }
        saveRecords()
    }

    /// Records for the given trip. Legacy records with tripId == nil are
    /// included for the current trip until migrateUnassigned runs.
    func records(for tripId: UUID?) -> [QueueRecord] {
        records.filter { $0.tripId == tripId || $0.tripId == nil }
    }

    /// One-time migration: give every unassigned record the current trip's
    /// id. Idempotent — after it runs there are no nil tripIds left.
    func migrateUnassigned(to tripId: UUID?) {
        guard let tripId else { return }
        var changed = false
        for index in records.indices where records[index].tripId == nil {
            records[index].tripId = tripId
            changed = true
        }
        if changed { saveRecords() }
    }

    /// Removes all records of a deleted trip.
    func deleteRecords(for tripId: UUID) {
        records.removeAll { $0.tripId == tripId }
        saveRecords()
    }

    // MARK: - Stats

    var totalCount: Int { records.count }

    var totalDuration: TimeInterval {
        records.reduce(0) { $0 + $1.duration }
    }

    var averageDuration: TimeInterval {
        guard !records.isEmpty else { return 0 }
        return totalDuration / TimeInterval(records.count)
    }

    var longestDuration: TimeInterval {
        records.map(\.duration).max() ?? 0
    }

    var longestRecord: QueueRecord? {
        records.max { $0.duration < $1.duration }
    }

    // MARK: - Timer

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.now = Date()
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func saveRecords() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: DataFolderManager.shared.fileURL(recordsFilename), options: .atomic)
    }

    private func saveSession() {
        if let session = currentSession,
           let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: sessionKey)
        } else {
            defaults.removeObject(forKey: sessionKey)
        }
    }

    private func load() {
        loadRecords()
        if let data = defaults.data(forKey: sessionKey),
           let decoded = try? JSONDecoder().decode(QueueSession.self, from: data) {
            currentSession = decoded
        }
    }

    /// Re-reads records from the data folder. The queue session is
    /// per-device and is never reloaded here.
    func reload() {
        loadRecords()
    }

    private func loadRecords() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(recordsFilename)),
           let decoded = try? JSONDecoder().decode([QueueRecord].self, from: data) {
            records = decoded.sorted { $0.startDate > $1.startDate }
            return
        }
        // Legacy: records still in UserDefaults. Migrate once, then drop.
        if let data = defaults.data(forKey: recordsKey),
           let decoded = try? JSONDecoder().decode([QueueRecord].self, from: data) {
            records = decoded.sorted { $0.startDate > $1.startDate }
            saveRecords()
            defaults.removeObject(forKey: recordsKey)
        }
    }
}
