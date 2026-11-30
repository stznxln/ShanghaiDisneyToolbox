import SwiftUI

// MARK: - Annual pass tab (optional feature)

struct PassListView: View {
    @EnvironmentObject private var passStore: PassStore
    @State private var showingAdd = false
    @State private var selectedPass: AnnualPass?

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }

    var body: some View {
        NavigationStack {
            List {
                if passStore.passes.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Text("还没有年卡")
                                .font(.headline)
                            Text("年卡是可选项，没有年卡、日票出行完全不用管它。有年卡的话，在这里添加，可以记录每次入园，算算去几次能回本。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                } else {
                    ForEach(passStore.passes) { pass in
                        Button {
                            selectedPass = pass
                        } label: {
                            PassCardView(pass: pass)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("添加年卡", systemImage: "plus")
                    }
                }
            }
            .navigationTitle("年卡")
            .sheet(isPresented: $showingAdd) {
                AddPassView()
            }
            .sheet(item: $selectedPass) { pass in
                PassDetailView(pass: pass)
            }
        }
    }
}

// MARK: - Pass card (liquid glass)

struct PassCardView: View {
    @EnvironmentObject private var passStore: PassStore
    let pass: AnnualPass

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }

    var body: some View {
        let count = passStore.visitCount(for: pass)
        let payback = passStore.payback(for: pass)
        let remaining = passStore.daysRemaining(for: pass)
        let expired = passStore.isExpired(pass)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pass.typeName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if !pass.holderName.isEmpty {
                        Text(pass.holderName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text("¥\(Int(pass.price))")
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            Text("\(dateFormatter.string(from: pass.startDate)) — \(dateFormatter.string(from: pass.endDate))")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                Text(expired ? "已过期" : "剩余 \(remaining) 天")
                    .font(.caption)
                    .foregroundStyle(expired ? .red : (remaining < 30 ? .red : .secondary))
                Text("已入园 \(count) 次")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("每次约 ¥\(Int(passStore.averageCostPerVisit(for: pass)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: min(1, payback.value / max(1, pass.price))) {
                Text(payback.brokenEven
                     ? "已回本（入园价值 ¥\(Int(payback.value))）"
                     : "回本进度 ¥\(Int(payback.value)) / ¥\(Int(pass.price))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .liquidGlassCard()
    }
}

// MARK: - Pass detail

struct PassDetailView: View {
    @EnvironmentObject private var passStore: PassStore
    @Environment(\.dismiss) private var dismiss
    let pass: AnnualPass

    @State private var showingAddVisit = false
    @State private var showingEdit = false
    @State private var showingDeleteConfirm = false

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PassCardView(pass: pass)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                Section("入园记录") {
                    let list = passStore.visits(for: pass)
                    if list.isEmpty {
                        Text("还没有入园记录，入园当天点“记录入园”记一次。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(list) { visit in
                            HStack {
                                Text(dateFormatter.string(from: visit.date))
                                if !visit.note.isEmpty {
                                    Text(visit.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                passStore.deleteVisit(list[index])
                            }
                        }
                    }
                    Button {
                        showingAddVisit = true
                    } label: {
                        Label("记录入园", systemImage: "plus")
                    }
                }

                Section {
                    Button("编辑年卡") {
                        showingEdit = true
                    }
                    Button("删除年卡", role: .destructive) {
                        showingDeleteConfirm = true
                    }
                }
            }
            .navigationTitle(pass.typeName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .sheet(isPresented: $showingAddVisit) {
                AddVisitView(pass: pass)
            }
            .sheet(isPresented: $showingEdit) {
                AddPassView(existingPass: pass)
            }
            .alert("删除这张年卡？", isPresented: $showingDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    passStore.deletePass(pass)
                    dismiss()
                }
            } message: {
                Text("将同时删除它的全部入园记录，这个操作不能撤销。")
            }
        }
    }
}

// MARK: - Record one entry

struct AddVisitView: View {
    @EnvironmentObject private var passStore: PassStore
    @Environment(\.dismiss) private var dismiss
    let pass: AnnualPass

    @State private var date = Date()
    @State private var note = ""
    @State private var showingDuplicateAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("入园日期") {
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }
                Section("备注") {
                    TextField("备注（可选）", text: $note)
                }
                Section {
                    Button("保存") {
                        if passStore.addVisit(passId: pass.id, date: date, note: note) {
                            dismiss()
                        } else {
                            showingDuplicateAlert = true
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("记录入园")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .alert("这一天已经记过了", isPresented: $showingDuplicateAlert) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("同一张年卡同一天只记一次。")
            }
        }
    }
}

// MARK: - Add / edit pass

struct AddPassView: View {
    @EnvironmentObject private var passStore: PassStore
    @Environment(\.dismiss) private var dismiss

    /// nil = 新建；非 nil = 编辑这张卡。
    var existingPass: AnnualPass? = nil

    @State private var selectedPresetIndex = 0
    @State private var customName = ""
    @State private var priceText = ""
    @State private var holderName = ""
    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 365, to: Date()) ?? Date()
    @State private var note = ""

    private var isCustom: Bool { selectedPresetIndex >= PassTypePreset.presets.count }

    private var typeName: String {
        isCustom ? customName.trimmingCharacters(in: .whitespacesAndNewlines)
            : PassTypePreset.presets[selectedPresetIndex].name
    }

    private var priceValue: Double { Double(priceText) ?? 0 }

    private var canSave: Bool {
        !typeName.isEmpty && priceValue > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("卡种") {
                    Picker("卡种", selection: $selectedPresetIndex) {
                        ForEach(0..<PassTypePreset.presets.count, id: \.self) { index in
                            Text(PassTypePreset.presets[index].name).tag(index)
                        }
                        Text("自定义").tag(PassTypePreset.presets.count)
                    }
                    .pickerStyle(.segmented)
                    if !isCustom {
                        Text(PassTypePreset.presets[selectedPresetIndex].note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        TextField("年卡名称", text: $customName)
                    }
                }

                Section("价格") {
                    HStack {
                        Text("¥")
                        TextField("价格", text: $priceText)
                            .keyboardType(.decimalPad)
                    }
                    Text("价格为参考，可修改。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("持卡人") {
                    TextField("持卡人姓名（可选）", text: $holderName)
                }

                Section("有效期") {
                    DatePicker("开始日期", selection: $startDate, displayedComponents: .date)
                    DatePicker("结束日期", selection: $endDate, displayedComponents: .date)
                }

                Section("备注") {
                    TextField("备注（可选）", text: $note)
                }

                Section {
                    Button(existingPass == nil ? "添加年卡" : "保存修改") {
                        savePass()
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(!canSave)
                }
            }
            .navigationTitle(existingPass == nil ? "添加年卡" : "编辑年卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if let existing = existingPass {
                    if let index = PassTypePreset.presets.firstIndex(where: { $0.name == existing.typeName }) {
                        selectedPresetIndex = index
                    } else {
                        selectedPresetIndex = PassTypePreset.presets.count
                        customName = existing.typeName
                    }
                    priceText = String(Int(existing.price))
                    holderName = existing.holderName
                    startDate = existing.startDate
                    endDate = existing.endDate
                    note = existing.note
                } else {
                    priceText = String(Int(PassTypePreset.presets[0].price))
                }
            }
            .onChange(of: selectedPresetIndex) { _, newIndex in
                if newIndex < PassTypePreset.presets.count {
                    priceText = String(Int(PassTypePreset.presets[newIndex].price))
                }
            }
            .onChange(of: startDate) { _, newStart in
                // Keep a 365-day validity when the start date moves (only
                // while adding; editing keeps the user's end date).
                if existingPass == nil {
                    endDate = Calendar.current.date(byAdding: .day, value: 365, to: newStart) ?? newStart
                }
            }
        }
    }

    private func savePass() {
        guard canSave else { return }
        if var existing = existingPass {
            existing.typeName = typeName
            existing.isCustom = isCustom
            existing.price = priceValue
            existing.holderName = holderName
            existing.startDate = startDate
            existing.endDate = endDate
            existing.note = note
            passStore.updatePass(existing)
        } else {
            passStore.addPass(AnnualPass(
                typeName: typeName,
                isCustom: isCustom,
                price: priceValue,
                startDate: startDate,
                endDate: endDate,
                holderName: holderName,
                note: note
            ))
        }
        dismiss()
    }
}
