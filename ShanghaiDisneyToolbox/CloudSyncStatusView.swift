import SwiftUI

/// iCloud sync row — top of the 行程 tab, under the trip switcher.
/// Sync is OFF by default: the toggle turns it on (only when this
/// binary is entitled for iCloud — otherwise it stays off and the
/// status says so). Shows the account/sync state honestly and offers
/// a manual 同步 button. Never shows 已同步 unless a download+upload
/// cycle actually succeeded.
struct CloudSyncStatusView: View {
    @EnvironmentObject private var syncManager: CloudSyncManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("iCloud 同步", isOn: Binding(
                get: { syncManager.isSyncEnabled },
                set: { syncManager.setSyncEnabled($0) }
            ))
            HStack(spacing: 10) {
                Image(systemName: syncManager.statusIcon)
                    .foregroundStyle(syncManager.statusColor)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(syncManager.statusText)
                        .font(.subheadline)
                    Text(syncManager.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("同步") {
                    syncManager.syncNow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!syncManager.isSyncEnabled || syncManager.isSyncing)
            }
        }
    }
}
