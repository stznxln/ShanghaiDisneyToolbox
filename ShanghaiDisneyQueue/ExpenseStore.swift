import Foundation
import SwiftUI

/// Expense tracking: amounts, categories, consumption location, optional photo.
final class ExpenseStore: ObservableObject {
    @Published private(set) var expenses: [Expense] = []
    @Published var budget: Double = 2000 {
        didSet { saveBudget() }
    }

    private let expensesKey = "shanghaiDisneyQueue.expenses"
    private let budgetKey = "shanghaiDisneyQueue.budget"
    private let defaults = UserDefaults.standard
    private let photoFolder = "ExpensePhotos"

    var totalSpent: Double {
        expenses.reduce(0) { $0 + $1.amount }
    }

    var remaining: Double { budget - totalSpent }

    func totalByCategory(_ category: ExpenseCategory) -> Double {
        expenses
            .filter { $0.category == category }
            .reduce(0) { $0 + $1.amount }
    }

    init() {
        load()
    }

    func add(_ expense: Expense) {
        expenses.append(expense)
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

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func saveExpenses() {
        guard let data = try? JSONEncoder().encode(expenses) else { return }
        defaults.set(data, forKey: expensesKey)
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
