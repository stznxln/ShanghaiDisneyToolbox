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
    private let budgetKey = "shanghaiDisneyQueue.budget"
    private let defaults = UserDefaults.standard
    private let photoFolder = "ExpensePhotos"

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
        load()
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

    // MARK: - iCloud sync

    /// Replaces or inserts an expense received from iCloud.
    func syncUpsert(_ expense: Expense) {
        if let index = expenses.firstIndex(where: { $0.id == expense.id }) {
            expenses[index] = expense
        } else {
            expenses.append(expense)
        }
        expenses.sort { $0.date > $1.date }
        saveExpenses()
    }

    func syncDelete(id: UUID) {
        guard let index = expenses.firstIndex(where: { $0.id == id }) else { return }
        ImageStore.delete(folder: photoFolder, filename: expenses[index].photoFilename)
        expenses.remove(at: index)
        saveExpenses()
    }

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func saveExpenses() {
        guard let data = try? JSONEncoder().encode(expenses) else { return }
        defaults.set(data, forKey: expensesKey)
        CloudSyncManager.shared.markDirty()
    }

    private func saveBudget() {
        defaults.set(budget, forKey: budgetKey)
    }

    private func load() {
        if let data = defaults.data(forKey: expensesKey),
           let decoded = try? JSONDecoder().decode([Expense].self, from: data) {
            expenses = decoded.sorted { $0.date > $1.date }
        }
        if defaults.object(forKey: budgetKey) != nil {
            budget = defaults.double(forKey: budgetKey)
        }
    }
}
