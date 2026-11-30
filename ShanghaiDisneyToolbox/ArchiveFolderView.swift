import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Archive folder picker — in the 行程 tab, under the trip switcher.
/// The user picks where the app's data files live; picking a folder in
/// iCloud Drive lets the system sync the data to their other devices
/// on the same Apple ID. No cloud-service code is involved.
struct ArchiveFolderView: View {
    @ObservedObject private var folderManager = DataFolderManager.shared
    @State private var showingPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("存档文件夹")
                .font(.subheadline)
            Text(folderManager.folderDisplayName)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("选择文件夹") {
                    showingPicker = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                if folderManager.isCustomFolder {
                    Button("恢复默认位置") {
                        folderManager.resetToDefault()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            Text("选 iCloud 云盘里的文件夹，就能在登录同一 Apple ID 的设备之间同步数据")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .sheet(isPresented: $showingPicker) {
            FolderPicker { url in
                DataFolderManager.shared.setFolder(url)
            }
        }
    }
}

/// Wraps UIDocumentPickerViewController for picking a folder.
struct FolderPicker: UIViewControllerRepresentable {
    var onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder], asCopy: false)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}
