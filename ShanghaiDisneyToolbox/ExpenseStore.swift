import Foundation
import SwiftUI

/// Expense tracking: amounts, categories, consumption location, optional photo.
/// Expenses are scoped per trip (see TripStore). The budget now lives on
/// the Trip (`Trip.budget`) and is the source of truth in the UI;
/// `budget` below is legacy storage from the single-trip version, kept
/// only so the old value can still be read for the trip migration.
final class ExpenseStore: ObservableObject {
    @Published private(set) var expenses: [Expense] = []
    @Published var budget: Double = 2000 {
        didSet { saveBudget() }
    }

    /// Set by ContentView from TripStore.currentTripId.
    var currentTripId: UUID?

    private let expensesKey = "shanghaiDisneyQueue.expenses"
    private let expensesFilename = "expenses.json"
    private let budgetKey = "shanghaiDisneyQueue.budget"
    private let defaults = UserDefaults.standard
    private let photoFolder = "ExpensePhotos"
    private var folderObserver: NSObjectProtocol?

    /// Expenses for the given trip. Legacy expenses with tripId == nil are
    /// included for the current trip until migrateUnassigned runs.
    func expenses(for tripId: UUID?) -> [Expense] {
        expenses.filter { $0.tripId == tripId || $0.tripId == nil }
            .sorted { $0.date > $1.date }
    }

    /// One-time migration: give every unassigned expense the current trip's id.
    func migrateUnassigned(to tripId: UUID?) {
        guard let tripId else { return }
        var changed = false
        for index in expenses.indices where expenses[index].tripId == nil {
            expenses[index].tripId = tripId
            changed = true
        }
        if changed { saveExpenses() }
    }

    var totalSpent: Double {
        expenses.reduce(0) { $0 + $1.amount }
    }

    var remaining: Double { budget - totalSpent }

    func totalSpent(for tripId: UUID?) -> Double {
        expenses(for: tripId).reduce(0) { $0 + $1.amount }
    }

    func remaining(for tripId: UUID?, budget: Double) -> Double {
        budget - totalSpent(for: tripId)
    }

    func totalByCategory(_ category: ExpenseCategory) -> Double {
        expenses
            .filter { $0.category == category }
            .reduce(0) { $0 + $1.amount }
    }

    func totalByCategory(_ category: ExpenseCategory, for tripId: UUID?) -> Double {
        expenses(for: tripId)
            .filter { $0.category == category }
            .reduce(0) { $0 + $1.amount }
    }

    init() {
        folderObserver = NotificationCenter.default.addObserver(
            forName: DataFolderManager.folderDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in self?.reload() }
        load()
    }

    deinit {
        if let folderObserver {
            NotificationCenter.default.removeObserver(folderObserver)
        }
    }

    func add(_ expense: Expense) {
        var stamped = expense
        stamped.tripId = currentTripId
        expenses.append(stamped)
        expenses.sort { $0.date > $1.date }
        saveExpenses()
    }

    func delete(at offsets: IndexSet) {
        for index in offsets {
            ImageStore.delete(folder: photoFolder, filename: expenses[index].photoFilename)
        }
        expenses.remove(atOffsets: offsets)
        saveExpenses()
    }

    func delete(_ expense: Expense) {
        guard let index = expenses.firstIndex(where: { $0.id == expense.id }) else { return }
        ImageStore.delete(folder: photoFolder, filename: expenses[index].photoFilename)
        expenses.remove(at: index)
        saveExpenses()
    }

    func clearAll() {
        for expense in expenses {
            ImageStore.delete(folder: photoFolder, filename: expense.photoFilename)
        }
        expenses.removeAll()
        saveExpenses()
    }

    /// Removes all expenses of a deleted trip (their photos are deleted too).
    func deleteExpenses(for tripId: UUID) {
        for expense in expenses where expense.tripId == tripId {
            ImageStore.delete(folder: photoFolder, filename: expense.photoFilename)
        }
        expenses.removeAll { $0.tripId == tripId }
        saveExpenses()
    }

    // MARK: - Persistence (JSON files in the data folder)

    private func saveExpenses() {
        guard let data = try? JSONEncoder().encode(expenses) else { return }
        try? data.write(to: DataFolderManager.shared.fileURL(expensesFilename), options: .atomic)
    }

    private func saveBudget() {
        defaults.set(budget, forKey: budgetKey)
    }

    private func load() {
        if let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(expensesFilename)),
           let decoded = try? JSONDecoder().decode([Expense].self, from: data) {
            expenses = decoded.sorted { $0.date > $1.date }
        } else if let data = defaults.data(forKey: expensesKey),
                  let decoded = try? JSONDecoder().decode([Expense].self, from: data) {
            // Legacy: expenses still in UserDefaults. Migrate once, then drop.
            expenses = decoded.sorted { $0.date > $1.date }
            saveExpenses()
            defaults.removeObject(forKey: expensesKey)
        }
        if defaults.object(forKey: budgetKey) != nil {
            budget = defaults.double(forKey: budgetKey)
        }
    }

    /// Re-reads expenses from the data folder. No-op if the file is
    /// missing — the in-memory data stays. The budget stays in
    /// UserDefaults and is never reloaded here.
    func reload() {
        guard let data = try? Data(contentsOf: DataFolderManager.shared.fileURL(expensesFilename)),
              let decoded = try? JSONDecoder().decode([Expense].self, from: data) else { return }
        expenses = decoded.sorted { $0.date > $1.date }
    }
}
