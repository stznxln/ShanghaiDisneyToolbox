import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var tripStore: TripStore
    @EnvironmentObject private var queueStore: QueueStore
    @EnvironmentObject private var collectionStore: CollectionStore
    @EnvironmentObject private var planStore: PlanStore
    @EnvironmentObject private var expenseStore: ExpenseStore
    @EnvironmentObject private var passStore: PassStore
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var showCelebration = false

    var body: some View {
        TabView {
            QueueListView()
                .tabItem {
                    Label("排队", systemImage: "list.bullet")
                }

            CollectionView()
                .tabItem {
                    Label("打卡", systemImage: "checkmark.seal")
                }

            PlanView()
                .tabItem {
                    Label("行程", systemImage: "calendar")
                }

            ExpenseView()
                .tabItem {
                    Label("记账", systemImage: "creditcard")
                }

            PassListView()
                .tabItem {
                    Label("年卡", systemImage: "ticket")
                }
        }
        .toolbarBackground(ParkTheme.tabBarTint, for: .tabBar)
        .preferredColorScheme(ParkTheme.isDark ? .dark : .light)
        .overlay {
            if showCelebration {
                CelebrationView()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .parkCelebration)) { _ in
            showCelebration = true
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                showCelebration = false
            }
        }
        .onAppear(perform: syncTripIds)
        .onChange(of: tripStore.currentTripId) { _, _ in
            syncTripIds()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                reloadAllStores()
            }
        }
    }

    /// Re-reads every store's files from the data folder, so files synced
    /// in from another device (e.g. via iCloud Drive) show up when the
    /// app comes back to the foreground. The queue session is per-device
    /// and is never reloaded.
    private func reloadAllStores() {
        tripStore.reload()
        queueStore.reload()
        collectionStore.reload()
        expenseStore.reload()
        planStore.reload()
        passStore.reload()
    }

    /// Single place that wires the current trip into the per-trip stores.
    /// Also runs the one-time migration of pre-trip data into the trip.
    private func syncTripIds() {
        let tripId = tripStore.currentTripId
        queueStore.currentTripId = tripId
        collectionStore.currentTripId = tripId
        planStore.currentTripId = tripId
        expenseStore.currentTripId = tripId
        // Pre-trip records were made when there was only one trip, so they
        // belong to the first (default) trip — not whichever trip happens
        // to be selected when the app first launches with this fix. The
        // migration is idempotent: after it runs once there are no
        // unassigned records left.
        let firstTripId = tripStore.trips.first?.id
        queueStore.migrateUnassigned(to: firstTripId)
        collectionStore.migrateUnassigned(to: firstTripId)
        planStore.migrateUnassigned(to: firstTripId)
        expenseStore.migrateUnassigned(to: firstTripId)
    }
}

// MARK: - Queue list

struct QueueListView: View {
    @EnvironmentObject private var store: QueueStore
    @EnvironmentObject private var collectionStore: CollectionStore
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var showingHistory = false

    var body: some View {
        NavigationStack {
            List {
                if let session = store.currentSession {
                    Section {
                        NavigationLink {
                            QueueDetailView(attraction: session.attraction)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("正在排队")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(session.attraction.name)
                                    .font(.parkHeadline)
                                Text(DurationFormatter.string(from: store.elapsed))
                                    .font(.system(size: 34, weight: .bold, design: .monospaced))
                                    .contentTransition(.numericText())
                                Text("开始于 \(session.startDate, format: .dateTime.hour().minute())")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                            .liquidGlassCard()
                        }
                        .parkClearRowBackground()
                    }
                }

                ForEach(AttractionData.lands, id: \.self) { land in
                    Section {
                        ForEach(AttractionData.attractions(in: land)) { attraction in
                            AttractionRow(attraction: attraction)
                        }
                    } header: {
                        ParkLandHeader(land: land)
                    }
                }
            }
            .parkTab()
            .navigationTitle("上海迪士尼排队")
            .toolbar {
                Button("记录") {
                    showingHistory = true
                }
            }
            .sheet(isPresented: $showingHistory) {
                HistoryView()
            }
        }
    }
}

struct AttractionRow: View {
    @EnvironmentObject private var store: QueueStore
    @EnvironmentObject private var collectionStore: CollectionStore
    let attraction: Attraction

    @State private var showingEndConfirm = false

    private var isCurrent: Bool { store.isQueueing(attraction) }
    private var canStart: Bool { !store.isQueueing }

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(ParkTheme.landColor(for: attraction.land))
                .frame(width: 9, height: 9)

            VStack(alignment: .leading, spacing: 4) {
                Text(attraction.name)
                    .font(.body)
                Text("\(attraction.type) · \(attraction.heightRequirement) · \(attraction.thrill) · 约\(attraction.durationMinutes)分钟")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isCurrent {
                HStack(spacing: 8) {
                    ParkProgressRing(
                        progress: store.elapsed / (120 * 60),
                        color: ParkTheme.landColor(for: attraction.land)
                    )
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(DurationFormatter.string(from: store.elapsed))
                            .font(.system(.body, design: .monospaced, weight: .semibold))
                            .foregroundStyle(.red)
                        HStack(spacing: 4) {
                            PulsingDot(color: ParkTheme.landColor(for: attraction.land))
                            Text("排队中")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                Button("停止并保存") {
                    showingEndConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.red)
                .alert("结束排队？", isPresented: $showingEndConfirm) {
                    Button("取消", role: .cancel) { }
                    Button("结束并保存记录", role: .destructive) {
                        endQueueAndCheckin()
                    }
                } message: {
                    Text("将保存一条记录：\(attraction.name)，排队 \(DurationFormatter.shortString(from: store.elapsed))。")
                }
            } else {
                Button(canStart ? "开始排队" : "排队中") {
                    store.startQueue(for: attraction)
                }
                .buttonStyle(ParkButtonStyle())
                .opacity(canStart ? 1 : 0.45)
                .disabled(!canStart)
            }
        }
        .contentShape(Rectangle())
        .parkRowBackground()
    }

    /// Ends the queue and auto-marks the attraction as collected
    /// (idempotent upsert — an existing photo/note is kept).
    private func endQueueAndCheckin() {
        guard let session = store.currentSession else { return }
        let attraction = session.attraction
        let isNew = !collectionStore.isCollected(attraction.name)
        store.endQueue()
        collectionStore.checkin(attraction: attraction)
        if isNew {
            NotificationCenter.default.post(name: .parkCelebration, object: nil)
        }
    }
}

// MARK: - Queue detail (big timer + end button)

struct QueueDetailView: View {
    @EnvironmentObject private var store: QueueStore
    @EnvironmentObject private var collectionStore: CollectionStore
    @Environment(\.dismiss) private var dismiss
    let attraction: Attraction

    @State private var showingEndConfirm = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 8) {
                Text(attraction.land)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(attraction.name)
                    .font(.parkTitle)
                    .multilineTextAlignment(.center)
                Text("\(attraction.type) · \(attraction.heightRequirement) · \(attraction.thrill) · 约\(attraction.durationMinutes)分钟")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let session = store.currentSession, session.attraction == attraction {
                Text(DurationFormatter.string(from: store.elapsed))
                    .font(.system(size: 64, weight: .bold, design: .monospaced))
                    .contentTransition(.numericText())
                Text("开始于 \(session.startDate, format: .dateTime.month().day().hour().minute())")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    showingEndConfirm = true
                } label: {
                    Text("结束排队")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .padding(.horizontal)
                .alert("结束排队？", isPresented: $showingEndConfirm) {
                    Button("取消", role: .cancel) { }
                    Button("结束并保存记录", role: .destructive) {
                        endQueueAndCheckin()
                        dismiss()
                    }
                } message: {
                    Text("将保存一条记录：\(attraction.name)，排队 \(DurationFormatter.shortString(from: store.elapsed))。")
                }
            } else {
                Text("当前没有在排这个项目")
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .parkBackground()
        .navigationTitle("排队计时")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func endQueueAndCheckin() {
        guard let session = store.currentSession else { return }
        let attraction = session.attraction
        let isNew = !collectionStore.isCollected(attraction.name)
        store.endQueue()
        collectionStore.checkin(attraction: attraction)
        if isNew {
            NotificationCenter.default.post(name: .parkCelebration, object: nil)
        }
    }
}

// MARK: - History + stats

struct HistoryView: View {
    @EnvironmentObject private var store: QueueStore
    @EnvironmentObject private var tripStore: TripStore
    @State private var showingClearConfirm = false
    @State private var scope: HistoryScope = .currentTrip

    enum HistoryScope: String, CaseIterable {
        case currentTrip = "本次出行"
        case all = "全部"
    }

    /// Records for the selected scope. Legacy records (tripId == nil) are
    /// included under 本次出行 until the migration stamps them to a trip.
    private var filteredRecords: [QueueRecord] {
        switch scope {
        case .currentTrip:
            return store.records(for: tripStore.currentTripId)
        case .all:
            return store.records
        }
    }

    private var totalCount: Int { filteredRecords.count }

    private var totalDuration: TimeInterval {
        filteredRecords.reduce(0) { $0 + $1.duration }
    }

    private var averageDuration: TimeInterval {
        guard !filteredRecords.isEmpty else { return 0 }
        return totalDuration / TimeInterval(filteredRecords.count)
    }

    private var longestDuration: TimeInterval {
        filteredRecords.map(\.duration).max() ?? 0
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("范围", selection: $scope) {
                        ForEach(HistoryScope.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .parkRowBackground()
                    HStack(spacing: 0) {
                        StatCell(title: "玩了", value: "\(totalCount)", unit: "个项目")
                        Divider()
                        StatCell(title: "累计排队", value: DurationFormatter.shortString(from: totalDuration), unit: "")
                        Divider()
                        StatCell(title: "平均排队", value: DurationFormatter.shortString(from: averageDuration), unit: "")
                        Divider()
                        StatCell(title: "最长一次", value: DurationFormatter.shortString(from: longestDuration), unit: "")
                    }
                    .parkRowBackground()
                }

                if filteredRecords.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Text("还没有已玩记录")
                                .font(.parkHeadline)
                            Text("去“排队”页选一个项目，开始排队，排到后点“结束排队”，这里就会出现记录。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .parkClearRowBackground()
                } else {
                    Section("全部记录（按时间倒序）") {
                        ForEach(filteredRecords) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(record.attractionName)
                                        .font(.body)
                                    Spacer()
                                    Text(DurationFormatter.string(from: record.duration))
                                        .font(.system(.body, design: .monospaced, weight: .semibold))
                                }
                                HStack {
                                    Text(record.land)
                                    Text(dateFormatter.string(from: record.startDate))
                                    Text("— \(dateFormatter.string(from: record.endDate))")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .parkRowBackground()
                        }
                        .onDelete { offsets in
                            // Offsets refer to the filtered list, so delete
                            // by id — deleting by offset from the full
                            // records array would remove the wrong rows.
                            for index in offsets {
                                store.deleteRecord(filteredRecords[index])
                            }
                        }
                    }
                }
            }
            .parkTab()
            .navigationTitle("已玩记录")
            .toolbar {
                if !filteredRecords.isEmpty {
                    Button("清空") {
                        showingClearConfirm = true
                    }
                }
            }
            .alert("清空这些记录？", isPresented: $showingClearConfirm) {
                Button("取消", role: .cancel) { }
                Button("清空", role: .destructive) {
                    store.clearRecords(filteredRecords)
                }
            } message: {
                Text("将删除当前范围内的 \(totalCount) 条记录，这个操作不能撤销。")
            }
        }
    }
}

struct StatCell: View {
    let title: String
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !unit.isEmpty {
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ContentView()
        .environmentObject(QueueStore())
        .environmentObject(CollectionStore())
        .environmentObject(ExpenseStore())
        .environmentObject(PlanStore())
        .environmentObject(TripStore())
        .environmentObject(PassStore())
}
