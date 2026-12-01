import SwiftUI

// MARK: - Add / edit trip

struct TripFormView: View {
    @EnvironmentObject private var tripStore: TripStore
    @EnvironmentObject private var passStore: PassStore
    @Environment(\.dismiss) private var dismiss

    /// nil = 新建出行；非 nil = 编辑这次出行。
    var existingTrip: Trip?

    @State private var name = ""
    @State private var startDate = Date()
    @State private var hasEndDate = false
    @State private var endDate = Date()
    @State private var ticketKind: TicketKind = .dayTicket
    @State private var linkedPassId: UUID?
    @State private var budgetText = "2000"
    @State private var note = ""

    private var budgetValue: Double { Double(budgetText) ?? 0 }

    private var defaultName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日出行"
        return formatter.string(from: startDate)
    }

    private var canSave: Bool {
        budgetValue >= 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("名称") {
                    TextField("出行名称", text: $name)
                    Text("留空会用日期自动命名。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("日期") {
                    DatePicker("开始日期", selection: $startDate, displayedComponents: .date)
                    Toggle("多日出行", isOn: $hasEndDate)
                    if hasEndDate {
                        DatePicker("结束日期", selection: $endDate, displayedComponents: .date)
                    }
                }

                Section("门票") {
                    Picker("票种", selection: $ticketKind) {
                        ForEach(TicketKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    if ticketKind == .annualPass {
                        if passStore.passes.isEmpty {
                            Text("还没有添加年卡，可以先去“年卡”页添加，或稍后再关联。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("关联年卡", selection: $linkedPassId) {
                                Text("暂不关联").tag(nil as UUID?)
                                ForEach(passStore.passes) { pass in
                                    Text(pass.typeName + (pass.holderName.isEmpty ? "" : " · \(pass.holderName)")).tag(pass.id as UUID?)
                                }
                            }
                        }
                    }
                }

                Section("预算") {
                    HStack {
                        Text("¥")
                        TextField("预算", text: $budgetText)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("备注") {
                    TextField("备注（可选）", text: $note)
                }

                Section {
                    Button(existingTrip == nil ? "新建出行" : "保存修改") {
                        saveTrip()
                    }
                    .buttonStyle(ParkButtonStyle())
                    .frame(maxWidth: .infinity)
                    .disabled(!canSave)
                }
            }
            .navigationTitle(existingTrip == nil ? "新建出行" : "编辑出行")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if let existing = existingTrip {
                    name = existing.name
                    startDate = existing.startDate
                    hasEndDate = existing.endDate != nil
                    endDate = existing.endDate ?? existing.startDate
                    ticketKind = existing.ticketKind
                    linkedPassId = existing.passId
                    budgetText = String(Int(existing.budget))
                    note = existing.note
                }
            }
            .onChange(of: ticketKind) { _, newKind in
                if newKind == .dayTicket {
                    linkedPassId = nil
                }
            }
        }
    }

    private func saveTrip() {
        let finalName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? defaultName : name.trimmingCharacters(in: .whitespacesAndNewlines)
        if var existing = existingTrip {
            existing.name = finalName
            existing.startDate = startDate
            existing.endDate = hasEndDate ? endDate : nil
            existing.ticketKind = ticketKind
            existing.passId = ticketKind == .annualPass ? linkedPassId : nil
            existing.budget = budgetValue
            existing.note = note
            tripStore.updateTrip(existing)
        } else {
            tripStore.addTrip(Trip(
                name: finalName,
                startDate: startDate,
                endDate: hasEndDate ? endDate : nil,
                ticketKind: ticketKind,
                passId: ticketKind == .annualPass ? linkedPassId : nil,
                budget: budgetValue,
                note: note
            ))
        }
        dismiss()
    }
}
