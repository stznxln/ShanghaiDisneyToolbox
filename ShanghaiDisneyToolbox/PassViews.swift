import SwiftUI

// MARK: - Annual pass tab (optional feature)

struct PassListView: View {
    @EnvironmentObject private var passStore: PassStore
    @ObservedObject private var themeManager = ThemeManager.shared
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
                                .font(.parkHeadline)
                            Text("年卡是可选项，没有年卡、日票出行完全不用管它。有年卡的话，在这里添加，可以记录每次入园，算算去几次能回本。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .parkClearRowBackground()
                } else {
                    ForEach(passStore.passes) { pass in
                        Button {
                            selectedPass = pass
                        } label: {
                            PassCardView(pass: pass)
                        }
                        .buttonStyle(.plain)
                        .parkClearRowBackground()
                    }
                }

                Section {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("添加年卡", systemImage: "plus")
                    }
                    .buttonStyle(ParkButtonStyle())
                }
                .parkClearRowBackground()
            }
            .parkTab()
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

// MARK: - Pass card (theme-park ticket)

/// Ticket outline: rounded rectangle with a circular notch cut out of each
/// side at the dashed-divider height. The notches are real cutouts in the
/// shape, so the pastel sky shows through them.
struct TicketShape: Shape {
    /// Divider height as a fraction of the card height (0...1).
    var notchY: CGFloat = 0.48
    var cornerRadius: CGFloat = 18
    var notchRadius: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        let minX = rect.minX
        let minY = rect.minY
        let maxX = rect.maxX
        let maxY = rect.maxY
        let r = cornerRadius
        let n = notchRadius
        let ny = minY + rect.height * notchY

        var path = Path()
        // Top edge, left to right.
        path.move(to: CGPoint(x: minX + r, y: minY))
        path.addLine(to: CGPoint(x: maxX - r, y: minY))
        path.addArc(center: CGPoint(x: maxX - r, y: minY + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: true)
        // Right edge down to the notch.
        path.addLine(to: CGPoint(x: maxX, y: ny - n))
        // Notch: arc dipping into the card (through its left side).
        path.addArc(center: CGPoint(x: maxX, y: ny), radius: n, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        // Right edge down to the bottom-right corner.
        path.addLine(to: CGPoint(x: maxX, y: maxY - r))
        path.addArc(center: CGPoint(x: maxX - r, y: maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: true)
        // Bottom edge, right to left.
        path.addLine(to: CGPoint(x: minX + r, y: maxY))
        path.addArc(center: CGPoint(x: minX + r, y: maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: true)
        // Left edge up to the notch.
        path.addLine(to: CGPoint(x: minX, y: ny + n))
        // Notch: arc dipping into the card (through its right side).
        path.addArc(center: CGPoint(x: minX, y: ny), radius: n, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: false)
        // Left edge up to the top-left corner.
        path.addLine(to: CGPoint(x: minX, y: minY + r))
        path.addArc(center: CGPoint(x: minX + r, y: minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// Horizontal dashed line for the ticket's perforation.
private struct TicketDividerLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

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
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pass.typeName)
                            .font(.parkHeadline)
                            .foregroundStyle(ParkTheme.ink)
                        if !pass.holderName.isEmpty {
                            Text(pass.holderName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text("¥\(Int(pass.price))")
                        .font(.parkHeadline)
                        .foregroundStyle(ParkTheme.ink)
                }
                Text("\(dateFormatter.string(from: pass.startDate)) — \(dateFormatter.string(from: pass.endDate))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding([.horizontal, .top])
            .padding(.bottom, 12)

            TicketDividerLine()
                .stroke(ParkTheme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                .frame(height: 1)
                .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 8) {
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
        }
        .background {
            TicketShape()
                .fill(
                    LinearGradient(
                        colors: [ParkTheme.palette.ticketTop, ParkTheme.palette.ticketBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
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
                    .buttonStyle(ParkButtonStyle())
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
                    .buttonStyle(ParkButtonStyle())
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
