import SwiftUI

/// Compact iCloud sync status row — top of the 行程 tab, under the trip
/// switcher. Shows the account/sync state honestly and offers a manual
/// 同步 button. Never shows 已同步 unless a download+upload cycle
/// actually succeeded.
struct CloudSyncStatusView: View {
    @EnvironmentObject private var syncManager: CloudSyncManager

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: syncManager.statusIcon)
                .foregroundStyle(syncManager.statusColor)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text("iCloud 同步")
                    .font(.subheadline)
                Text(syncManager.statusDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if case .synced = syncManager.status {
                Text(syncManager.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("同步") {
                syncManager.syncNow()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(syncManager.isSyncing)
        }
    }
}
