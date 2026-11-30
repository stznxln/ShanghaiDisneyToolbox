import Foundation
import SwiftUI

final class QueueStore: ObservableObject {
    @Published private(set) var currentSession: QueueSession?
    @Published private(set) var records: [QueueRecord] = []
    /// Updated once per second while queueing, so list rows and the big timer refresh.
    @Published private(set) var now: Date = Date()
    /// Set by ContentView from TripStore.currentTripId. New records are
    /// stamped with it; nil (legacy) records show under 全部 only.
    var currentTripId: UUID?

    private var timer: Timer?
    private let recordsKey = "shanghaiDisneyQueue.records"
    private let sessionKey = "shanghaiDisneyQueue.currentSession"
    private let defaults = UserDefaults.standard

    init() {
        load()
        if currentSession != nil {
            startTimer()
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
        defaults.set(data, forKey: recordsKey)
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
        if let data = defaults.data(forKey: recordsKey),
           let decoded = try? JSONDecoder().decode([QueueRecord].self, from: data) {
            records = decoded.sorted { $0.startDate > $1.startDate }
        }
        if let data = defaults.data(forKey: sessionKey),
           let decoded = try? JSONDecoder().decode(QueueSession.self, from: data) {
            currentSession = decoded
        }
    }
}
