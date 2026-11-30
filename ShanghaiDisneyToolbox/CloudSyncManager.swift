import CloudKit
import CryptoKit
import Foundation
import Security
import SwiftUI

/// iCloud sync (CloudKit private database) — full sync: text + photos.
///
/// Local-first overlay: all data still lives in UserDefaults + Documents
/// exactly as before; this manager mirrors it to the user's private
/// CloudKit database and merges changes back. With no iCloud account, no
/// network, or any sync error, the app keeps working locally — sync is
/// best-effort and never blocks the UI.
///
/// Sync is OFF by default and turned on from the 行程 tab. The
/// CKContainer is created only after the toggle is on AND the binary's
/// own entitlements carry the iCloud service + container id — creating
/// one without the entitlement throws an uncaught CKException at init
/// and kills the app at launch (e.g. a LiveContainer guest signed
/// without iCloud entitlements). When unentitled, sync stays off and
/// the status row says so instead of crashing.
///
/// How it works
/// - Record types (recordName = the model's UUID string): Trip,
///   QueueRecord, Checkin, Expense, AnnualPass. Plan items + checklist
///   ride inside the Trip record as JSON; pass visits ride inside the
///   AnnualPass record as JSON. Every record carries `updatedAt`.
/// - Deletions sync via Tombstone records (entityType / entityId /
///   deletedAt). Tombstones are kept permanently: they are tiny and
///   deleting them early could make an offline device resurrect data.
/// - Conflict rule: last-write-wins by `updatedAt`. A record the user
///   edited locally since the last sync is never overwritten by the
///   cloud copy; a local edit always wins over a tombstone (deleting
///   user data silently is worse than resurrecting a deleted record).
/// - Change detection: the manager keeps a snapshot (per-entity content
///   hash + last synced `updatedAt`) in UserDefaults. Stores call
///   `markDirty()` from their save methods; uploads are debounced ~2s.
///   Download runs on launch (only when sync is on), on foreground, and
///   from the manual 同步 button. On upload failure the data stays dirty
///   and retries later.
/// - Photos: uploaded as CKAsset from the local Documents file, and on
///   download copied back into the same Documents folder under the same
///   UUID filename. A record whose photo file is missing still syncs
///   and displays — it just shows no photo, never a crash.
/// - The currently-queueing session is NOT synced (ephemeral, per device),
///   and the selected current trip is a per-device preference.
final class CloudSyncManager: ObservableObject {
    static let shared = CloudSyncManager()
    static let containerIdentifier = "iCloud.com.stznxln.ShanghaiDisneyToolbox"

    enum Status: Equatable {
        case disabled
        case notEntitled
        case unknown
        case noAccount
        case restricted
        case syncing
        case synced(Date)
        case failed(String)
    }

    @Published private(set) var status: Status = .disabled
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncDate: Date?

    /// Sync is OFF by default — the user turns it on from the 行程 tab.
    /// Nothing CloudKit touches the process until then, so an install
    /// without the iCloud entitlement can never crash at launch.
    @Published private(set) var isSyncEnabled = false

    // MARK: - Status text / icon (Chinese UI)

    var statusText: String {
        switch status {
        case .disabled: "同步已关闭"
        case .notEntitled: "未获得 iCloud 权限"
        case .unknown: "尚未同步"
        case .noAccount: "未登录 iCloud"
        case .restricted: "iCloud 受限"
        case .syncing: "正在同步…"
        case .synced: "已同步"
        case .failed: "同步失败"
        }
    }

    var statusIcon: String {
        switch status {
        case .disabled: "icloud.slash"
        case .notEntitled: "exclamationmark.icloud"
        case .unknown: "icloud"
        case .noAccount: "icloud.slash"
        case .restricted: "exclamationmark.icloud"
        case .syncing: "icloud.and.arrow.up"
        case .synced: "checkmark.icloud"
        case .failed: "exclamationmark.icloud.fill"
        }
    }

    var statusColor: Color {
        switch status {
        case .synced: .green
        case .failed: .red
        case .notEntitled: .red
        case .syncing: .accentColor
        default: .secondary
        }
    }

    var statusDetail: String {
        switch status {
        case .disabled: "打开开关后，在登录同一 Apple ID 的设备间同步"
        case .notEntitled: "当前签名没有 iCloud 权限，同步不可用"
        case .unknown: "打开 App 时会自动同步"
        case .noAccount: "请在系统设置里登录 iCloud"
        case .restricted: "当前帐号不允许使用 iCloud"
        case .syncing: "正在与 iCloud 同步…"
        case .synced(let date): "上次同步 \(Self.timeFormatter.string(from: date))"
        case .failed(let message): message
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    // MARK: - Stores (weak — DisneyQueueApp owns them)

    private weak var tripStore: TripStore?
    private weak var queueStore: QueueStore?
    private weak var collectionStore: CollectionStore?
    private weak var expenseStore: ExpenseStore?
    private weak var planStore: PlanStore?
    private weak var passStore: PassStore?

    /// Created only when sync is turned on AND this binary is entitled
    /// for iCloud. Creating a CKContainer without the entitlement throws
    /// an uncaught CKException at init — Swift do/catch cannot catch it —
    /// and kills the app at launch. That is why the container is lazy,
    /// optional, and never touched while sync is off.
    private var container: CKContainer?
    private var database: CKDatabase? { container?.privateCloudDatabase }
    private let defaults = UserDefaults.standard
    private let enabledKey = "shanghaiDisneyQueue.cloudSync.enabled"

    private var configured = false
    private var needsSync = false
    private var syncInProgress = false
    private var pendingSync = false
    private var isApplyingRemote = false
    private var debounceWorkItem: DispatchWorkItem?
    private var lastForegroundSync = Date.distantPast

    /// Snapshot: per synced entity, its content hash + last synced updatedAt.
    /// Key = "<RecordType>:<recordName>".
    private var snapshot = SyncSnapshot()

    /// Tombstone entity ids fetched in the current download phase, plus the
    /// tombstone records themselves (for resurrection handling in upload).
    private var fetchedTombstones: [String: CKRecord] = [:]
    /// Cloud record ids queued for deletion (tombstoned entities whose
    /// cloud record still exists).
    private var pendingCloudDeletions: [CKRecord.ID] = []

    private let snapshotKey = "shanghaiDisneyQueue.cloudSync.snapshot"
    private let lastSyncKey = "shanghaiDisneyQueue.cloudSync.lastSync"
    private let checkinPhotoFolder = "CheckinPhotos"
    private let expensePhotoFolder = "ExpensePhotos"

    private init() {
        loadSnapshot()
        if let last = defaults.object(forKey: lastSyncKey) as? Date {
            lastSyncDate = last
        }
        isSyncEnabled = defaults.bool(forKey: enabledKey)
        if isSyncEnabled {
            // Re-check every launch: the app may have been re-signed
            // (e.g. moved into LiveContainer) since sync was enabled.
            if Self.hasICloudEntitlement() {
                container = CKContainer(identifier: containerIdentifier)
            } else {
                isSyncEnabled = false
                defaults.set(false, forKey: enabledKey)
                status = .notEntitled
            }
        }
    }

    // MARK: - Public API

    func configure(
        tripStore: TripStore,
        queueStore: QueueStore,
        collectionStore: CollectionStore,
        expenseStore: ExpenseStore,
        planStore: PlanStore,
        passStore: PassStore
    ) {
        self.tripStore = tripStore
        self.queueStore = queueStore
        self.collectionStore = collectionStore
        self.expenseStore = expenseStore
        self.planStore = planStore
        self.passStore = passStore
        configured = true
        if needsSync { scheduleDebouncedSync() }
    }

    /// Called from every store's save method. Cheap: just flags + debounce.
    /// Safe to call before configure() and from any thread.
    func markDirty() {
        if Thread.isMainThread {
            markDirtyOnMain()
        } else {
            DispatchQueue.main.async { [weak self] in self?.markDirtyOnMain() }
        }
    }

    private func markDirtyOnMain() {
        needsSync = true
        guard configured, isSyncEnabled, !isApplyingRemote else { return }
        scheduleDebouncedSync()
    }

    /// Manual sync (the 同步 button). Fire-and-forget.
    func syncNow() {
        Task { await sync() }
    }

    /// First sync after launch.
    func startInitialSync() async {
        await sync()
    }

    /// Sync when the app comes to the foreground, throttled to once a minute.
    func syncOnForeground() {
        guard Date().timeIntervalSince(lastForegroundSync) > 60 else { return }
        lastForegroundSync = Date()
        syncNow()
    }

    /// Turns sync on/off from the 行程 tab toggle. Turning it on first
    /// checks the binary's own entitlements — without the iCloud
    /// entitlement, creating the CKContainer would throw an uncaught
    /// CKException and kill the app, so sync stays off instead.
    func setSyncEnabled(_ enabled: Bool) {
        if enabled {
            guard Self.hasICloudEntitlement() else {
                isSyncEnabled = false
                defaults.set(false, forKey: enabledKey)
                setStatus(.notEntitled)
                return
            }
            if container == nil {
                container = CKContainer(identifier: containerIdentifier)
            }
            isSyncEnabled = true
            defaults.set(true, forKey: enabledKey)
            setStatus(.unknown)
            syncNow()
        } else {
            isSyncEnabled = false
            defaults.set(false, forKey: enabledKey)
            setStatus(.disabled)
        }
    }

    /// Reads this process's own code-signing entitlements (no CloudKit
    /// touched). True only when the binary carries
    /// com.apple.developer.icloud-services containing CloudKit AND
    /// com.apple.developer.icloud-container-identifiers containing our
    /// container id. Anything unreadable counts as not entitled.
    private static func hasICloudEntitlement() -> Bool {
        var code: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess,
              let code else { return false }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let infoDict = info as? NSDictionary,
              let entitlements = infoDict[kSecCodeInfoEntitlementsDict] as? [String: Any] else { return false }
        let services = entitlements["com.apple.developer.icloud-services"]
        let hasService: Bool
        if let list = services as? [String] {
            hasService = list.contains("CloudKit")
        } else if let value = services as? String {
            hasService = value == "CloudKit"
        } else {
            hasService = false
        }
        guard hasService else { return false }
        if let containers = entitlements["com.apple.developer.icloud-container-identifiers"] as? [String] {
            return containers.contains(containerIdentifier)
        }
        return false
    }

    // MARK: - Sync cycle

    /// One full cycle: download + apply, then upload. Never throws to the
    /// caller — failures are reported via `status` and retried later.
    func sync() async {
        guard configured, isSyncEnabled, let container else { return }
        if syncInProgress {
            pendingSync = true
            return
        }
        syncInProgress = true
        defer {
            syncInProgress = false
            if pendingSync {
                pendingSync = false
                Task { await self.sync() }
            }
        }
        setStatus(.syncing)
        setSyncing(true)
        defer { setSyncing(false) }
        do {
            let accountStatus = try await container.accountStatus()
            switch accountStatus {
            case .available:
                break
            case .noAccount:
                setStatus(.noAccount)
                return
            case .restricted:
                setStatus(.restricted)
                return
            case .couldNotDetermine:
                throw SyncError.accountUnknown
            case .temporarilyUnavailable:
                throw SyncError.accountUnknown
            @unknown default:
                throw SyncError.accountUnknown
            }
            let download = try await fetchAllFromCloud()
            await MainActor.run { self.applyDownload(download) }
            let batch = await MainActor.run { self.buildUpload() }
            try await commitUpload(batch)
            let now = Date()
            await MainActor.run {
                self.lastSyncDate = now
                self.needsSync = false
            }
            defaults.set(now, forKey: lastSyncKey)
            setStatus(.synced(now))
        } catch {
            setStatus(.failed(shortErrorMessage(error)))
            await MainActor.run { self.needsSync = true }
        }
    }

    // MARK: - Download

    private struct CloudDownload {
        var tombstones: [CKRecord] = []
        var recordsByType: [String: [CKRecord]] = [:]
    }

    private func fetchAllFromCloud() async throws -> CloudDownload {
        var download = CloudDownload()
        download.tombstones = try await fetchAllRecords(ofType: "Tombstone")
        for type in ["Trip", "QueueRecord", "Checkin", "Expense", "AnnualPass"] {
            download.recordsByType[type] = try await fetchAllRecords(ofType: type)
        }
        return download
    }

    private func fetchAllRecords(ofType type: String) async throws -> [CKRecord] {
        var results: [CKRecord] = []
        let query = CKQuery(recordType: type, predicate: NSPredicate(value: true))
        guard let db = database else { throw SyncError.notEntitled }
        var (matchResults, cursor) = try await db.records(matching: query)
        while true {
            for (_, result) in matchResults {
                if case .success(let record) = result {
                    results.append(record)
                }
            }
            guard let nextCursor = cursor else { break }
            (matchResults, cursor) = try await db.records(continuingMatchFrom: nextCursor)
        }
        return results
    }

    /// Applies a download to the local stores. Runs on the main actor.
    /// Updates the snapshot so the following upload does not re-push what
    /// was just downloaded.
    private func applyDownload(_ download: CloudDownload) {
        isApplyingRemote = true
        defer { isApplyingRemote = false }

        fetchedTombstones = [:]
        for record in download.tombstones {
            if let entityId = string(record, "entityId") {
                fetchedTombstones[entityId] = record
            }
        }
        let fetchedEntityIDs = Set(download.recordsByType.values.flatMap { $0.map(\.recordID.recordName) })

        applyTombstones(fetchedEntityIDs: fetchedEntityIDs)
        for (type, records) in download.recordsByType {
            for record in records {
                applyCloudRecord(type: type, record: record)
            }
        }
    }

    private func applyTombstones(fetchedEntityIDs: Set<String>) {
        for (entityId, record) in fetchedTombstones {
            guard let entityType = string(record, "entityType"),
                  let deletedAt = date(record, "deletedAt"),
                  let id = UUID(uuidString: entityId) else { continue }
            let key = snapshotKey(type: entityType, id: entityId)
            // A local edit since the last sync wins over the tombstone —
            // silently deleting user data is worse than resurrecting it.
            if localEntityExists(type: entityType, idString: entityId),
               localHash(type: entityType, id: id) != snapshot.entries[key]?.hash {
                continue
            }
            if let entry = snapshot.entries[key], deletedAt <= entry.updatedAt {
                continue // already resurrected after this delete
            }
            deleteLocalEntity(type: entityType, id: id)
            snapshot.entries.removeValue(forKey: key)
            if fetchedEntityIDs.contains(entityId) {
                pendingCloudDeletions.append(CKRecord.ID(recordName: entityId))
            }
        }
    }

    private func applyCloudRecord(type: String, record: CKRecord) {
        let recordName = record.recordID.recordName
        guard let id = UUID(uuidString: recordName) else { return }
        // A tombstone for this entity wins over the record itself.
        if fetchedTombstones[recordName] != nil { return }
        let cloudUpdatedAt = updatedAt(record)
        let key = snapshotKey(type: type, id: recordName)
        if localEntityExists(type: type, idString: recordName) {
            guard let entry = snapshot.entries[key] else {
                // Local copy was never synced — keep it; it will upload.
                return
            }
            // Local changed since last sync? Local wins.
            if localHash(type: type, id: id) != entry.hash { return }
            // Unchanged locally: cloud wins only if newer.
            guard cloudUpdatedAt > entry.updatedAt else { return }
        }
        guard applyRecordToStore(type: type, record: record, id: id) else { return }
        // Snapshot now matches the cloud state.
        snapshot.entries[key] = SyncEntry(
            hash: localHash(type: type, id: id) ?? "",
            updatedAt: cloudUpdatedAt
        )
    }

    /// Decodes one cloud record into the matching store. Returns false if
    /// the record is malformed (skipped, never crashes).
    private func applyRecordToStore(type: String, record: CKRecord, id: UUID) -> Bool {
        switch type {
        case "Trip":
            guard let trip = trip(from: record),
                  let planItems = decodeJSON(string(record, "planItems"), as: [PlanItem].self),
                  let checklist = decodeJSON(string(record, "checklist"), as: [ChecklistItem].self) else { return false }
            tripStore?.syncUpsert(trip)
            planStore?.syncReplaceItems(for: id, planItems: planItems, checklist: checklist)
            return true
        case "QueueRecord":
            guard let queueRecord = queueRecord(from: record) else { return false }
            queueStore?.syncUpsert(queueRecord)
            return true
        case "Checkin":
            guard let checkin = checkin(from: record) else { return false }
            saveDownloadedPhoto(folder: checkinPhotoFolder, filename: checkin.photoFilename, asset: record["photo"] as? CKAsset)
            collectionStore?.syncUpsert(checkin)
            return true
        case "Expense":
            guard let expense = expense(from: record) else { return false }
            saveDownloadedPhoto(folder: expensePhotoFolder, filename: expense.photoFilename, asset: record["photo"] as? CKAsset)
            expenseStore?.syncUpsert(expense)
            return true
        case "AnnualPass":
            guard let (pass, visits) = annualPass(from: record) else { return false }
            passStore?.syncUpsert(pass, visits: visits)
            return true
        default:
            return false
        }
    }

    private func deleteLocalEntity(type: String, id: UUID) {
        switch type {
        case "Trip": _ = tripStore?.syncDelete(id: id)
        case "QueueRecord": queueStore?.syncDelete(id: id)
        case "Checkin": collectionStore?.syncDelete(id: id)
        case "Expense": expenseStore?.syncDelete(id: id)
        case "AnnualPass": passStore?.syncDelete(id: id)
        default: break
        }
    }

    // MARK: - Upload

    private struct UploadBatch {
        var recordsToSave: [CKRecord] = []
        var recordIDsToDelete: [CKRecord.ID] = []
        var snapshotUpserts: [String: SyncEntry] = [:]
        var snapshotRemovals: [String] = []
    }

    private func buildUpload() -> UploadBatch {
        var batch = UploadBatch()
        let now = Date()
        for entity in allLocalEntities() {
            let key = snapshotKey(type: entity.type, id: entity.id.uuidString)
            let contentHash = hash(of: entity.dict)
            // A tombstone exists for this entity: it was deleted elsewhere
            // but is still present locally — re-upload it (resurrection).
            let forceUpload = fetchedTombstones[entity.id.uuidString] != nil
            if !forceUpload, snapshot.entries[key]?.hash == contentHash { continue }
            batch.recordsToSave.append(record(
                type: entity.type, id: entity.id,
                dict: entity.dict, photoAsset: entity.photoAsset, updatedAt: now
            ))
            batch.snapshotUpserts[key] = SyncEntry(hash: contentHash, updatedAt: now)
        }
        // Local deletions: in the snapshot but gone locally.
        for key in snapshot.entries.keys {
            guard let (type, entityId) = parseSnapshotKey(key) else { continue }
            if localEntityExists(type: type, idString: entityId) { continue }
            if fetchedTombstones[entityId] == nil {
                let tombstone = CKRecord(
                    recordType: "Tombstone",
                    recordID: CKRecord.ID(recordName: "tombstone-\(type)-\(entityId)")
                )
                tombstone["entityType"] = type
                tombstone["entityId"] = entityId
                tombstone["deletedAt"] = now
                batch.recordsToSave.append(tombstone)
            }
            batch.recordIDsToDelete.append(CKRecord.ID(recordName: entityId))
            batch.snapshotRemovals.append(key)
        }
        // Resurrected entities: delete their tombstones from the cloud.
        for (entityId, tombstone) in fetchedTombstones {
            guard let type = string(tombstone, "entityType"),
                  localEntityExists(type: type, idString: entityId) else { continue }
            batch.recordIDsToDelete.append(tombstone.recordID)
        }
        batch.recordIDsToDelete.append(contentsOf: pendingCloudDeletions)
        pendingCloudDeletions = []
        return batch
    }

    private func commitUpload(_ batch: UploadBatch) async throws {
        if !batch.recordsToSave.isEmpty || !batch.recordIDsToDelete.isEmpty {
            do {
                guard let db = database else { throw SyncError.notEntitled }
                _ = try await db.modifyRecords(
                    saving: batch.recordsToSave,
                    deleting: batch.recordIDsToDelete,
                    savePolicy: .allKeys
                )
            } catch {
                // Deleting a cloud record that is already gone is not a
                // real failure — ignore those per-record errors.
                if !isIgnorablePartialFailure(error, deleting: Set(batch.recordIDsToDelete)) {
                    throw error
                }
            }
        }
        await MainActor.run {
            for (key, entry) in batch.snapshotUpserts {
                self.snapshot.entries[key] = entry
            }
            for key in batch.snapshotRemovals {
                self.snapshot.entries.removeValue(forKey: key)
            }
            self.saveSnapshot()
        }
    }

    private func isIgnorablePartialFailure(_ error: Error, deleting recordIDs: Set<CKRecord.ID>) -> Bool {
        guard let ckError = error as? CKError,
              ckError.code == .partialFailure,
              let partials = ckError.userInfo[CKPartialErrorsByItemIDKey] as? [AnyHashable: Any],
              !partials.isEmpty else { return false }
        return partials.allSatisfy { key, value in
            guard let id = key as? CKRecord.ID,
                  recordIDs.contains(id),
                  let err = value as? CKError,
                  err.code == .unknownItem else { return false }
            return true
        }
    }

    // MARK: - Local entity enumeration (main actor)

    private struct LocalEntity {
        let type: String
        let id: UUID
        let dict: [String: Any]
        let photoAsset: CKAsset?
    }

    private func allLocalEntities() -> [LocalEntity] {
        var entities: [LocalEntity] = []
        for trip in tripStore?.trips ?? [] {
            entities.append(LocalEntity(type: "Trip", id: trip.id, dict: dict(for: trip), photoAsset: nil))
        }
        for record in queueStore?.records ?? [] {
            entities.append(LocalEntity(type: "QueueRecord", id: record.id, dict: dict(for: record), photoAsset: nil))
        }
        for checkin in collectionStore?.checkins ?? [] {
            entities.append(LocalEntity(
                type: "Checkin", id: checkin.id, dict: dict(for: checkin),
                photoAsset: photoAsset(folder: checkinPhotoFolder, filename: checkin.photoFilename)
            ))
        }
        for expense in expenseStore?.expenses ?? [] {
            entities.append(LocalEntity(
                type: "Expense", id: expense.id, dict: dict(for: expense),
                photoAsset: photoAsset(folder: expensePhotoFolder, filename: expense.photoFilename)
            ))
        }
        for pass in passStore?.passes ?? [] {
            entities.append(LocalEntity(type: "AnnualPass", id: pass.id, dict: dict(for: pass), photoAsset: nil))
        }
        return entities
    }

    private func localEntityExists(type: String, idString: String) -> Bool {
        guard let id = UUID(uuidString: idString) else { return false }
        switch type {
        case "Trip": return tripStore?.trips.contains { $0.id == id } ?? false
        case "QueueRecord": return queueStore?.records.contains { $0.id == id } ?? false
        case "Checkin": return collectionStore?.checkins.contains { $0.id == id } ?? false
        case "Expense": return expenseStore?.expenses.contains { $0.id == id } ?? false
        case "AnnualPass": return passStore?.passes.contains { $0.id == id } ?? false
        default: return false
        }
    }

    private func localHash(type: String, id: UUID) -> String? {
        guard let dict = syncDictForLocalEntity(type: type, id: id) else { return nil }
        return hash(of: dict)
    }

    private func syncDictForLocalEntity(type: String, id: UUID) -> [String: Any]? {
        switch type {
        case "Trip": return tripStore?.trips.first { $0.id == id }.map { dict(for: $0) }
        case "QueueRecord": return queueStore?.records.first { $0.id == id }.map { dict(for: $0) }
        case "Checkin": return collectionStore?.checkins.first { $0.id == id }.map { dict(for: $0) }
        case "Expense": return expenseStore?.expenses.first { $0.id == id }.map { dict(for: $0) }
        case "AnnualPass": return passStore?.passes.first { $0.id == id }.map { dict(for: $0) }
        default: return nil
        }
    }

    // MARK: - Sync dicts (content hashed + mapped to CKRecord fields)

    private func dict(for trip: Trip) -> [String: Any] {
        var dict: [String: Any] = [
            "name": trip.name,
            "startDate": syncDate(trip.startDate),
            "ticketKind": trip.ticketKind.rawValue,
            "budget": trip.budget,
            "note": trip.note,
            "planItems": jsonString(planStore?.planItems(for: trip.id) ?? []),
            "checklist": jsonString(planStore?.checklist(for: trip.id) ?? []),
        ]
        if let endDate = trip.endDate { dict["endDate"] = syncDate(endDate) }
        if let passId = trip.passId { dict["passId"] = passId }
        return dict
    }

    private func dict(for record: QueueRecord) -> [String: Any] {
        var dict: [String: Any] = [
            "attractionName": record.attractionName,
            "land": record.land,
            "startDate": syncDate(record.startDate),
            "endDate": syncDate(record.endDate),
            "duration": record.duration,
        ]
        if let tripId = record.tripId { dict["tripId"] = tripId }
        return dict
    }

    private func dict(for checkin: Checkin) -> [String: Any] {
        var dict: [String: Any] = [
            "attractionName": checkin.attractionName,
            "land": checkin.land,
            "date": syncDate(checkin.date),
            "note": checkin.note,
        ]
        if let tripId = checkin.tripId { dict["tripId"] = tripId }
        if let photoFilename = checkin.photoFilename { dict["photoFilename"] = photoFilename }
        return dict
    }

    private func dict(for expense: Expense) -> [String: Any] {
        var dict: [String: Any] = [
            "amount": expense.amount,
            "category": expense.category.rawValue,
            "locationName": expense.locationName,
            "locationType": expense.locationType,
            "date": syncDate(expense.date),
            "note": expense.note,
        ]
        if let tripId = expense.tripId { dict["tripId"] = tripId }
        if let photoFilename = expense.photoFilename { dict["photoFilename"] = photoFilename }
        return dict
    }

    private func dict(for pass: AnnualPass) -> [String: Any] {
        [
            "typeName": pass.typeName,
            "isCustom": pass.isCustom,
            "price": pass.price,
            "startDate": syncDate(pass.startDate),
            "endDate": syncDate(pass.endDate),
            "holderName": pass.holderName,
            "note": pass.note,
            "visits": jsonString(passStore?.visits(for: pass) ?? []),
        ]
    }

    // MARK: - CKRecord mapping

    private func record(type: String, id: UUID, dict: [String: Any], photoAsset: CKAsset?, updatedAt: Date) -> CKRecord {
        let record = CKRecord(recordType: type, recordID: CKRecord.ID(recordName: id.uuidString))
        for (key, value) in dict {
            switch value {
            case let v as String: record[key] = v
            case let v as Date: record[key] = v
            case let v as Double: record[key] = v as NSNumber
            case let v as Bool: record[key] = v as NSNumber
            case let v as UUID: record[key] = v.uuidString
            default: break
            }
        }
        if let photoAsset { record["photo"] = photoAsset }
        record["updatedAt"] = updatedAt
        return record
    }

    private func trip(from record: CKRecord) -> Trip? {
        guard let name = string(record, "name"),
              let startDate = date(record, "startDate"),
              let ticketKindRaw = string(record, "ticketKind"),
              let ticketKind = TicketKind(rawValue: ticketKindRaw),
              let budget = double(record, "budget") else { return nil }
        return Trip(
            id: UUID(uuidString: record.recordID.recordName) ?? UUID(),
            name: name,
            startDate: syncDate(startDate),
            endDate: date(record, "endDate").map(syncDate),
            ticketKind: ticketKind,
            passId: uuid(record, "passId"),
            budget: budget,
            note: string(record, "note") ?? ""
        )
    }

    private func queueRecord(from record: CKRecord) -> QueueRecord? {
        guard let attractionName = string(record, "attractionName"),
              let land = string(record, "land"),
              let startDate = date(record, "startDate"),
              let endDate = date(record, "endDate"),
              let duration = double(record, "duration") else { return nil }
        return QueueRecord(
            id: UUID(uuidString: record.recordID.recordName) ?? UUID(),
            attractionName: attractionName,
            land: land,
            startDate: syncDate(startDate),
            endDate: syncDate(endDate),
            duration: duration,
            tripId: uuid(record, "tripId")
        )
    }

    private func checkin(from record: CKRecord) -> Checkin? {
        guard let attractionName = string(record, "attractionName"),
              let land = string(record, "land"),
              let date = date(record, "date") else { return nil }
        return Checkin(
            id: UUID(uuidString: record.recordID.recordName) ?? UUID(),
            attractionName: attractionName,
            land: land,
            date: syncDate(date),
            note: string(record, "note") ?? "",
            photoFilename: string(record, "photoFilename"),
            tripId: uuid(record, "tripId")
        )
    }

    private func expense(from record: CKRecord) -> Expense? {
        guard let amount = double(record, "amount"),
              let categoryRaw = string(record, "category"),
              let category = ExpenseCategory(rawValue: categoryRaw),
              let locationName = string(record, "locationName"),
              let locationType = string(record, "locationType"),
              let date = date(record, "date") else { return nil }
        return Expense(
            id: UUID(uuidString: record.recordID.recordName) ?? UUID(),
            amount: amount,
            category: category,
            locationName: locationName,
            locationType: locationType,
            date: syncDate(date),
            note: string(record, "note") ?? "",
            photoFilename: string(record, "photoFilename"),
            tripId: uuid(record, "tripId")
        )
    }

    private func annualPass(from record: CKRecord) -> (AnnualPass, [PassVisit])? {
        guard let typeName = string(record, "typeName"),
              let price = double(record, "price"),
              let startDate = date(record, "startDate"),
              let endDate = date(record, "endDate") else { return nil }
        let pass = AnnualPass(
            id: UUID(uuidString: record.recordID.recordName) ?? UUID(),
            typeName: typeName,
            isCustom: bool(record, "isCustom") ?? false,
            price: price,
            startDate: syncDate(startDate),
            endDate: syncDate(endDate),
            holderName: string(record, "holderName") ?? "",
            note: string(record, "note") ?? ""
        )
        // A present-but-corrupt visits JSON must not wipe the local
        // entries — skip the whole record instead.
        let visits: [PassVisit]
        if let visitsString = string(record, "visits") {
            guard let decoded = decodeJSON(visitsString, as: [PassVisit].self) else { return nil }
            visits = decoded
        } else {
            visits = []
        }
        return (pass, visits)
    }

    // MARK: - Photos

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func photoAsset(folder: String, filename: String?) -> CKAsset? {
        guard let filename else { return nil }
        let url = documentsURL
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return CKAsset(fileURL: url)
    }

    /// Copies a downloaded photo asset into the local Documents folder
    /// under the same filename. Missing asset / copy failure is fine —
    /// the record still syncs, it just shows no photo.
    private func saveDownloadedPhoto(folder: String, filename: String?, asset: CKAsset?) {
        guard let filename, let fileURL = asset?.fileURL else { return }
        let folderURL = documentsURL.appendingPathComponent(folder, isDirectory: true)
        let destURL = folderURL.appendingPathComponent(filename)
        guard !FileManager.default.fileExists(atPath: destURL.path) else { return }
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        try? FileManager.default.copyItem(at: fileURL, to: destURL)
    }

    // MARK: - Helpers

    /// Dates are quantized to milliseconds so a CloudKit round-trip
    /// produces exactly the same value (and therefore the same hash).
    private func syncDate(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 * 1000).rounded() / 1000)
    }

    private func string(_ record: CKRecord, _ key: String) -> String? {
        record[key] as? String
    }

    private func date(_ record: CKRecord, _ key: String) -> Date? {
        record[key] as? Date
    }

    private func double(_ record: CKRecord, _ key: String) -> Double? {
        (record[key] as? NSNumber)?.doubleValue
    }

    private func bool(_ record: CKRecord, _ key: String) -> Bool? {
        (record[key] as? NSNumber)?.boolValue
    }

    private func uuid(_ record: CKRecord, _ key: String) -> UUID? {
        (record[key] as? String).flatMap(UUID.init(uuidString:))
    }

    private func updatedAt(_ record: CKRecord) -> Date {
        (record["updatedAt"] as? Date) ?? .distantPast
    }

    private func jsonString<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value) else { return "[]" }
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    private func decodeJSON<T: Decodable>(_ string: String?, as type: T.Type) -> T? {
        guard let string, let data = string.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func canonicalJSONValue(_ value: Any) -> Any {
        switch value {
        case let v as Date: return v.timeIntervalSince1970
        case let v as UUID: return v.uuidString
        case let v as [String: Any]:
            return Dictionary(uniqueKeysWithValues: v.map { ($0.key, canonicalJSONValue($0.value)) })
        case let v as [Any]: return v.map { canonicalJSONValue($0) }
        default: return value
        }
    }

    private func hash(of dict: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(
            withJSONObject: canonicalJSONValue(dict),
            options: [.sortedKeys]
        ) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func snapshotKey(type: String, id: String) -> String {
        "\(type):\(id)"
    }

    private func parseSnapshotKey(_ key: String) -> (String, String)? {
        let parts = key.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        return (String(parts[0]), String(parts[1]))
    }

    private func scheduleDebouncedSync() {
        debounceWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            Task { await self?.sync() }
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: workItem)
    }

    private func setStatus(_ newStatus: Status) {
        if Thread.isMainThread {
            status = newStatus
        } else {
            DispatchQueue.main.async { self.status = newStatus }
        }
    }

    private func setSyncing(_ value: Bool) {
        if Thread.isMainThread {
            isSyncing = value
        } else {
            DispatchQueue.main.async { self.isSyncing = value }
        }
    }

    private func shortErrorMessage(_ error: Error) -> String {
        if let ckError = error as? CKError {
            switch ckError.code {
            case .notAuthenticated: return "未登录 iCloud"
            case .networkUnavailable, .networkFailure: return "网络不可用"
            case .quotaExceeded: return "iCloud 空间不足"
            case .serverRecordChanged: return "云端有冲突，请重试"
            default: break
            }
        }
        if let syncError = error as? SyncError {
            switch syncError {
            case .accountUnknown: return "无法确认 iCloud 帐户状态"
            case .notEntitled: return "未获得 iCloud 权限"
            }
        }
        return "同步失败，请重试"
    }

    // MARK: - Snapshot persistence

    private struct SyncEntry: Codable {
        var hash: String
        var updatedAt: Date
    }

    private struct SyncSnapshot: Codable {
        var entries: [String: SyncEntry] = [:]
    }

    private func loadSnapshot() {
        if let data = defaults.data(forKey: snapshotKey),
           let decoded = try? JSONDecoder().decode(SyncSnapshot.self, from: data) {
            snapshot = decoded
        }
    }

    private func saveSnapshot() {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    private enum SyncError: Error {
        case accountUnknown
        case notEntitled
    }
}
