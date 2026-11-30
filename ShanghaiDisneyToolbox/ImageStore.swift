import Foundation
import UIKit

/// Saves check-in / expense photos as JPEG files under the data folder
/// (see DataFolderManager — the folder the user picked, or Documents).
/// Folders: "CheckinPhotos", "ExpensePhotos". Photos are never uploaded
/// anywhere; they only move with the data folder the user chose.
enum ImageStore {
    static func save(_ image: UIImage, folder: String) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        let filename = UUID().uuidString + ".jpg"
        let url = folderURL(folder).appendingPathComponent(filename)
        do {
            try FileManager.default.createDirectory(at: folderURL(folder), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return filename
        } catch {
            return nil
        }
    }

    static func load(folder: String, filename: String) -> UIImage? {
        let url = folderURL(folder).appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    static func delete(folder: String, filename: String?) {
        guard let filename else { return }
        try? FileManager.default.removeItem(at: folderURL(folder).appendingPathComponent(filename))
    }

    private static func folderURL(_ folder: String) -> URL {
        DataFolderManager.shared.folderURL
            .appendingPathComponent(folder, isDirectory: true)
    }
}
