import PhotosUI
import SwiftUI

// MARK: - Expense tab

struct ExpenseView: View {
    @EnvironmentObject private var expenseStore: ExpenseStore
    @EnvironmentObject private var tripStore: TripStore
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var showingAdd = false
    @State private var showingBudgetAlert = false
    @State private var budgetText = ""

    /// Budget lives on the current Trip (TripStore is the source of truth);
    /// ExpenseStore.budget is legacy storage from the single-trip version.
    private var currentBudget: Double { tripStore.currentTrip?.budget ?? 0 }

    private var currentExpenses: [Expense] {
        expenseStore.expenses(for: tripStore.currentTripId)
    }

    private var groupedExpenses: [(day: Date, items: [Expense])] {
        let grouped = Dictionary(grouping: currentExpenses) { expense in
            Calendar.current.startOfDay(for: expense.date)
        }
        return grouped
            .map { (day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    private var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        HStack(spacing: 0) {
                            StatCell(title: "总花费", value: "¥\(Int(expenseStore.totalSpent(for: tripStore.currentTripId)))", unit: "")
                            Divider()
                            StatCell(title: "预算", value: "¥\(Int(currentBudget))", unit: "")
                            Divider()
                            StatCell(title: "还剩", value: "¥\(Int(expenseStore.remaining(for: tripStore.currentTripId, budget: currentBudget)))", unit: "")
                        }
                        Button("设预算") {
                            budgetText = String(Int(currentBudget))
                            showingBudgetAlert = true
                        }
                        .buttonStyle(ParkButtonStyle())
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 4)
                    .liquidGlassCard()
                }
                .parkClearRowBackground()

                Section("按分类") {
                    ForEach(ExpenseCategory.allCases, id: \.self) { category in
                        let total = expenseStore.totalByCategory(category, for: tripStore.currentTripId)
                        if total > 0 {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(ParkTheme.categoryColor(for: category).opacity(0.25))
                                        .frame(width: 34, height: 34)
                                    Image(systemName: ParkTheme.categoryIcon(for: category))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(ParkTheme.categoryColor(for: category))
                                }
                                Text(category.rawValue)
                                Spacer()
                                Text("¥\(Int(total))")
                                    .font(.system(.body, design: .monospaced))
                            }
                            .parkRowBackground()
                        }
                    }
                }

                if currentExpenses.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Text("还没有消费记录")
                                .font(.headline)
                            Text("点右上角 + 记一笔，选消费地点，还能拍张小票或照片留着。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .parkClearRowBackground()
                } else {
                    ForEach(groupedExpenses, id: \.day) { group in
                        Section(dayFormatter.string(from: group.day)) {
                            ForEach(group.items) { expense in
                                ExpenseRow(expense: expense)
                                    .parkRowBackground()
                            }
                            .onDelete { offsets in
                                for index in offsets {
                                    expenseStore.delete(group.items[index])
                                }
                            }
                        }
                    }
                }
            }
            .parkTab()
            .navigationTitle("记账")
            .toolbar {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddExpenseView()
            }
            .alert("设置预算", isPresented: $showingBudgetAlert) {
                TextField("预算金额", text: $budgetText)
                    .keyboardType(.decimalPad)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    if let value = Double(budgetText), value >= 0,
                       var trip = tripStore.currentTrip {
                        trip.budget = value
                        tripStore.updateTrip(trip)
                    }
                }
            } message: {
                Text("预算用来算“还剩多少钱”，只存在本机。")
            }
        }
    }
}

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            if let filename = expense.photoFilename,
               let image = ImageStore.load(folder: "ExpensePhotos", filename: filename) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                ZStack {
                    Circle()
                        .fill(ParkTheme.categoryColor(for: expense.category).opacity(0.25))
                        .frame(width: 44, height: 44)
                    Image(systemName: ParkTheme.categoryIcon(for: expense.category))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(ParkTheme.categoryColor(for: expense.category))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(expense.locationName)
                        .font(.body)
                        .lineLimit(1)
                    Spacer()
                    Text("¥\(expense.amount, specifier: "%.2f")")
                        .font(.system(.body, design: .monospaced, weight: .semibold))
                }
                HStack(spacing: 6) {
                    Text(expense.category.rawValue)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(ParkTheme.categoryColor(for: expense.category).opacity(0.2))
                        .clipShape(Capsule())
                    Text(expense.locationType)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !expense.note.isEmpty {
                        Text(expense.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}

// MARK: - Add expense sheet

struct AddExpenseView: View {
    @EnvironmentObject private var expenseStore: ExpenseStore
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var category: ExpenseCategory = .food
    @State private var locationType = "餐厅"
    @State private var presetName = SpendLocations.restaurants.first ?? ""
    @State private var useCustomLocation = false
    @State private var customLocationName = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var pendingImage: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var showingCamera = false

    private var presetNames: [String] {
        SpendLocations.names(for: locationType)
    }

    private var finalLocationName: String {
        if useCustomLocation || presetNames.isEmpty {
            return customLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return presetName
    }

    private var amountValue: Double {
        Double(amountText) ?? 0
    }

    private var canSave: Bool {
        amountValue > 0 && !finalLocationName.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("金额") {
                    HStack {
                        Text("¥")
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("分类") {
                    Picker("分类", selection: $category) {
                        ForEach(ExpenseCategory.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("消费地点") {
                    Picker("地点类型", selection: $locationType) {
                        ForEach(SpendLocations.locationTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    if !presetNames.isEmpty {
                        Picker("地点名称", selection: $presetName) {
                            ForEach(presetNames, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                        Toggle("自定义地点名称", isOn: $useCustomLocation)
                    }
                    if useCustomLocation || presetNames.isEmpty {
                        TextField("地点名称", text: $customLocationName)
                    }
                }

                Section("时间") {
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }

                Section("备注") {
                    TextField("备注（可选）", text: $note, axis: .vertical)
                }

                Section("照片") {
                    if let image = pendingImage ?? pickedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Button("删除照片", role: .destructive) {
                            pendingImage = nil
                            pickedImage = nil
                        }
                    } else {
                        Text("可以拍小票、菜单或买的东西")
                            .foregroundStyle(.secondary)
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("从相册选择", systemImage: "photo.on.rectangle")
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("拍照", systemImage: "camera")
                        }
                    }
                }

                Section {
                    Button("保存") {
                        saveExpense()
                    }
                    .buttonStyle(ParkButtonStyle())
                    .frame(maxWidth: .infinity)
                    .disabled(!canSave)
                }
            }
            .navigationTitle("记一笔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onChange(of: locationType) { _, newType in
                let names = SpendLocations.names(for: newType)
                presetName = names.first ?? ""
                useCustomLocation = names.isEmpty
            }
            .onChange(of: photoItem) { _, newItem in
                Task {
                    guard let newItem,
                          let data = try? await newItem.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else { return }
                    pickedImage = image
                }
            }
            .onChange(of: pickedImage) { _, newImage in
                if newImage != nil { pendingImage = newImage }
            }
            .sheet(isPresented: $showingCamera) {
                CameraPicker(selectedImage: $pickedImage)
            }
        }
    }

    private func saveExpense() {
        guard canSave else { return }
        var photoFilename: String?
        if let image = pendingImage ?? pickedImage {
            photoFilename = ImageStore.save(image, folder: "ExpensePhotos")
        }
        expenseStore.add(Expense(
            amount: amountValue,
            category: category,
            locationName: finalLocationName,
            locationType: locationType,
            date: date,
            note: note,
            photoFilename: photoFilename
        ))
        dismiss()
    }
}
