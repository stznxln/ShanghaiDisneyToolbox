import SwiftUI

// MARK: - Trip plan tab (multi-trip)

struct PlanView: View {
    @EnvironmentObject private var tripStore: TripStore
    @EnvironmentObject private var planStore: PlanStore
    @EnvironmentObject private var queueStore: QueueStore
    @EnvironmentObject private var collectionStore: CollectionStore
    @EnvironmentObject private var passStore: PassStore
    @EnvironmentObject private var expenseStore: ExpenseStore
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var showingAddPlan = false
    @State private var showingTripForm = false
    @State private var editingTrip: Trip?
    @State private var showingDeleteTripConfirm = false
    @State private var newChecklistTitle = ""

    private var currentTrip: Trip? { tripStore.currentTrip }

    private var currentPlanItems: [PlanItem] {
        planStore.planItems(for: tripStore.currentTripId)
    }

    private var currentChecklist: [ChecklistItem] {
        planStore.checklist(for: tripStore.currentTripId)
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }

    var body: some View {
        NavigationStack {
            List {
                // MARK: Trip switcher + card
                Section {
                    HStack {
                        Menu {
                            ForEach(tripStore.trips) { trip in
                                Button {
                                    tripStore.setCurrentTrip(trip)
                                } label: {
                                    Label(
                                        trip.name,
                                        systemImage: trip.id == tripStore.currentTripId ? "checkmark" : "calendar"
                                    )
                                }
                            }
                            Divider()
                            Button {
                                editingTrip = nil
                                showingTripForm = true
                            } label: {
                                Label("新建出行", systemImage: "plus")
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(currentTrip?.name ?? "出行")
                                    .font(.headline)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if tripStore.trips.count > 1 {
                            Button(role: .destructive) {
                                showingDeleteTripConfirm = true
                            } label: {
                                Label("删除这次出行", systemImage: "trash")
                                    .font(.caption)
                            }
                        }
                    }
                    .parkClearRowBackground()

                    if let trip = currentTrip {
                        VStack(alignment: .leading, spacing: 8) {
                            CastleSilhouette()
                                .frame(height: 64)
                                .frame(maxWidth: .infinity)
                            HStack {
                                Text(dateFormatter.string(from: trip.startDate))
                                if let end = trip.endDate, !Calendar.current.isDate(end, inSameDayAs: trip.startDate) {
                                    Text("— \(dateFormatter.string(from: end))")
                                }
                                Spacer()
                            }
                            .font(.subheadline)
                            if let days = tripStore.daysUntilTrip {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    if days == 0 {
                                        Text("就是今天！")
                                            .font(.parkTitle)
                                            .foregroundStyle(ParkTheme.ink)
                                    } else {
                                        Text("\(days)")
                                            .font(.parkBigNumber(44))
                                            .foregroundStyle(ParkTheme.accent)
                                        Text("天后出发")
                                            .font(.parkHeadline)
                                            .foregroundStyle(ParkTheme.ink)
                                    }
                                }
                            }
                            HStack(spacing: 12) {
                                Text(trip.ticketKind == .dayTicket ? "日票" : "年卡")
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(ParkTheme.accent.opacity(0.25))
                                    .clipShape(Capsule())
                                if let passId = trip.passId,
                                   let pass = passStore.pass(for: passId) {
                                    Text(pass.typeName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text("预算 ¥\(Int(trip.budget))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if !trip.note.isEmpty {
                                Text(trip.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Button("编辑这次出行") {
                                editingTrip = trip
                                showingTripForm = true
                            }
                            .font(.caption)
                        }
                        .padding()
                        .liquidGlassCard()
                        .parkClearRowBackground()
                    }
                }

                Section {
                    ArchiveFolderView()
                }
                .parkClearRowBackground()

                Section("主题") {
                    ThemePickerView()
                }
                .parkClearRowBackground()

                Section("今日计划") {
                    if currentPlanItems.isEmpty {
                        Text("还没有计划，点下面“添加项目”把想玩的加进来，上下拖动可以调顺序。")
                            .foregroundStyle(.secondary)
                            .parkClearRowBackground()
                    } else {
                        ForEach(currentPlanItems) { item in
                            HStack {
                                Button {
                                    planStore.togglePlan(item)
                                } label: {
                                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(item.done ? .green : .secondary)
                                }
                                .buttonStyle(.plain)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.attractionName)
                                        .strikethrough(item.done)
                                    Text(item.land)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .parkRowBackground()
                        }
                        .onMove { source, destination in
                            planStore.movePlan(currentPlanItems, from: source, to: destination)
                        }
                        .onDelete { offsets in
                            planStore.removePlan(currentPlanItems, at: offsets)
                        }
                    }
                    Button {
                        showingAddPlan = true
                    } label: {
                        Label("添加项目", systemImage: "plus")
                    }
                    .buttonStyle(ParkButtonStyle())
                    .parkClearRowBackground()
                }

                Section("出发清单") {
                    ForEach(currentChecklist) { item in
                        HStack {
                            Button {
                                planStore.toggleChecklist(item)
                            } label: {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.done ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                            Text(item.title)
                                .strikethrough(item.done)
                            Spacer()
                        }
                        .parkRowBackground()
                    }
                    .onDelete { offsets in
                        planStore.deleteChecklist(currentChecklist, at: offsets)
                    }
                    HStack {
                        TextField("加一项要带的东西", text: $newChecklistTitle)
                            .onSubmit { addChecklistItem() }
                        Button("添加") {
                            addChecklistItem()
                        }
                        .disabled(newChecklistTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .parkRowBackground()
                }
            }
            .parkTab()
            .navigationTitle("行程")
            .toolbar {
                EditButton()
            }
            .sheet(isPresented: $showingAddPlan) {
                AddPlanItemSheet()
            }
            .sheet(isPresented: $showingTripForm) {
                TripFormView(existingTrip: editingTrip)
            }
            .alert("删除这次出行？", isPresented: $showingDeleteTripConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    if let trip = currentTrip {
                        planStore.deleteAllItems(for: trip.id)
                        queueStore.deleteRecords(for: trip.id)
                        collectionStore.deleteCheckins(for: trip.id)
                        expenseStore.deleteExpenses(for: trip.id)
                        _ = tripStore.deleteTrip(trip)
                    }
                }
            } message: {
                Text("这次出行的计划、清单、排队记录、打卡和消费记录都会一起删掉，这个操作不能撤销。")
            }
        }
    }

    private func addChecklistItem() {
        planStore.addChecklist(title: newChecklistTitle)
        newChecklistTitle = ""
    }
}

// MARK: - Pick an attraction to add to the plan

struct AddPlanItemSheet: View {
    @EnvironmentObject private var planStore: PlanStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(AttractionData.lands, id: \.self) { land in
                    Section {
                        ForEach(AttractionData.attractions(in: land)) { attraction in
                            Button {
                                planStore.addToPlan(attraction: attraction)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(attraction.name)
                                            .foregroundStyle(.primary)
                                        Text("\(attraction.type) · 约\(attraction.durationMinutes)分钟")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if planStore.isInPlan(attraction.name) {
                                        Text("已添加")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .disabled(planStore.isInPlan(attraction.name))
                            .parkRowBackground()
                        }
                    } header: {
                        ParkLandHeader(land: land)
                    }
                }
            }
            .parkTab()
            .navigationTitle("添加项目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
