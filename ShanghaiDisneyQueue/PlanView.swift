import SwiftUI

// MARK: - Trip plan tab

struct PlanView: View {
    @EnvironmentObject private var planStore: PlanStore
    @State private var showingAddPlan = false
    @State private var hasTripDate = false
    @State private var newChecklistTitle = ""

    var body: some View {
        NavigationStack {
            List {
                Section("出行日期") {
                    Toggle("已定出行日期", isOn: $hasTripDate)
                    if hasTripDate {
                        DatePicker(
                            "出行日期",
                            selection: Binding(
                                get: { planStore.tripDate ?? Date() },
                                set: { planStore.tripDate = $0 }
                            ),
                            displayedComponents: .date
                        )
                        if let days = planStore.daysUntilTrip {
                            Text(days == 0 ? "就是今天，玩得开心！" : "距出发还有 \(days) 天")
                                .foregroundStyle(.secondary)
                        } else if let tripDate = planStore.tripDate, tripDate < Date() {
                            Text("这个日期已经过去了")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("日期未定，先把想玩的排进计划里")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("今日计划") {
                    if planStore.planItems.isEmpty {
                        Text("还没有计划，点下面“添加项目”把想玩的加进来，上下拖动可以调顺序。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(planStore.planItems) { item in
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
                        }
                        .onMove(perform: planStore.movePlan)
                        .onDelete(perform: planStore.removePlan)
                    }
                    Button {
                        showingAddPlan = true
                    } label: {
                        Label("添加项目", systemImage: "plus")
                    }
                }

                Section("出发清单") {
                    ForEach(planStore.checklist) { item in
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
                    }
                    .onDelete(perform: planStore.deleteChecklist)
                    HStack {
                        TextField("加一项要带的东西", text: $newChecklistTitle)
                            .onSubmit { addChecklistItem() }
                        Button("添加") {
                            addChecklistItem()
                        }
                        .disabled(newChecklistTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .navigationTitle("行程")
            .toolbar {
                EditButton()
            }
            .sheet(isPresented: $showingAddPlan) {
                AddPlanItemSheet()
            }
            .onAppear {
                hasTripDate = planStore.tripDate != nil
            }
            .onChange(of: hasTripDate) { _, newValue in
                if newValue {
                    if planStore.tripDate == nil {
                        planStore.tripDate = Date()
                    }
                } else {
                    planStore.tripDate = nil
                }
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
                    Section(land) {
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
                        }
                    }
                }
            }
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
