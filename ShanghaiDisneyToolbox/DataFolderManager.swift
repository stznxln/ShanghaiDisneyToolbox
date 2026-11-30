import Foundation
import SwiftUI

/// The folder that holds all of the app's data files (trips, queue
/// records, check-ins, expenses, plan, passes) and the photo folders.
/// Default is the app's Documents directory. The user can pick another
/// folder — for example a folder in iCloud Drive, which the system then
/// syncs to their other devices on the same Apple ID. The choice is
/// kept as a bookmark so it survives relaunches. (On iOS the picked URL
/// is already security-scoped, so the bookmark is created and resolved
/// with no special option — .withSecurityScope is macOS-only — and
/// access is held with startAccessingSecurityScopedResource.)
///
/// This replaces the old cloud sync (removed): no cloud-service code,
/// no special entitlement, nothing is uploaded by the app itself — the
/// system file provider does the syncing.
final class DataFolderManager: ObservableObject {
    static let shared = DataFolderManager()

    /// Posted (on the main thread) after the folder changed; stores
    /// observe it and re-read their files.
    static let folderDidChangeNotification = Notification.Name("DataFolderManager.folderDidChange")

    /// Data files that live in the folder (and are moved when switching).
    static let dataFilenames = [
        "trips.json",
        "queueRecords.json",
        "checkins.json",
        "expenses.json",
        "planItems.json",
        "checklistItems.json",
        "passes.json",
        "passVisits.json",
    ]

    /// Photo folders that live in the folder (and are moved when switching).
    static let photoFolderNames = [
        "CheckinPhotos",
        "ExpensePhotos",
    ]

    @Published private(set) var folderURL: URL
    @Published private(set) var isCustomFolder: Bool

    private let bookmarkKey = "shanghaiDisneyQueue.dataFolder.bookmark"
    private let defaults = UserDefaults.standard
    private var accessingURL: URL?

    var folderDisplayName: String {
        isCustomFolder ? folderURL.lastPathComponent : "App 默认位置"
    }

    func fileURL(_ name: String) -> URL {
        folderURL.appendingPathComponent(name)
    }

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = defaults.data(forKey: bookmarkKey) {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) {
                if stale,
                   let newData = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                    defaults.set(newData, forKey: bookmarkKey)
                }
                if url.startAccessingSecurityScopedResource() {
                    accessingURL = url
                }
                folderURL = url
                isCustomFolder = true
                return
            }
            // The bookmark no longer resolves — drop it and use Documents.
            defaults.removeObject(forKey: bookmarkKey)
        }
        folderURL = documents
        isCustomFolder = false
    }

    /// Switches to a folder the user picked (e.g. in iCloud Drive).
    /// Moves data files + photo folders that don't already exist in the
    /// new folder, then tells the stores to reload.
    func setFolder(_ url: URL) {
        let oldFolder = folderURL
        guard url != oldFolder else { return }
        // Hold access to the new folder before doing anything with it.
        let newAccess = url.startAccessingSecurityScopedResource()
        guard let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) else {
            if newAccess { url.stopAccessingSecurityScopedResource() }
            return
        }
        defaults.set(bookmark, forKey: bookmarkKey)
        migrate(from: oldFolder, to: url)
        stopAccess()
        if newAccess { accessingURL = url }
        folderURL = url
        isCustomFolder = true
        NotificationCenter.default.post(name: Self.folderDidChangeNotification, object: nil)
    }

    /// Goes back to the app's Documents directory, moving data back.
    func resetToDefault() {
        let oldFolder = folderURL
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        guard oldFolder != documents else { return }
        defaults.removeObject(forKey: bookmarkKey)
        migrate(from: oldFolder, to: documents)
        stopAccess()
        folderURL = documents
        isCustomFolder = false
        NotificationCenter.default.post(name: Self.folderDidChangeNotification, object: nil)
    }

    private func stopAccess() {
        if let accessingURL {
            accessingURL.stopAccessingSecurityScopedResource()
            self.accessingURL = nil
        }
    }

    /// Moves data files + photo folders that exist in `from` but not in
    /// `to`. Files already present in `to` (e.g. newer data from another
    /// device) are left alone, and so are the old copies.
    private func migrate(from oldFolder: URL, to newFolder: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(at: newFolder, withIntermediateDirectories: true)
        for name in Self.dataFilenames {
            let src = oldFolder.appendingPathComponent(name)
            let dst = newFolder.appendingPathComponent(name)
            if fm.fileExists(atPath: src.path), !fm.fileExists(atPath: dst.path) {
                try? fm.moveItem(at: src, to: dst)
            }
        }
        for name in Self.photoFolderNames {
            let src = oldFolder.appendingPathComponent(name, isDirectory: true)
            let dst = newFolder.appendingPathComponent(name, isDirectory: true)
            if fm.fileExists(atPath: src.path), !fm.fileExists(atPath: dst.path) {
                try? fm.moveItem(at: src, to: dst)
            }
        }
    }
}
