import Foundation
import SwiftUI

/// Trip plan: an optional trip date, today's ordered plan, and a packing checklist.
final class PlanStore: ObservableObject {
    /// nil = 未定出行日期.
    @Published var tripDate: Date? {
        didSet { saveTripDate() }
    }
    @Published var planItems: [PlanItem] = [] {
        didSet { savePlanItems() }
    }
    @Published var checklist: [ChecklistItem] = [] {
        didSet { saveChecklist() }
    }

    private let tripDateKey = "shanghaiDisneyQueue.plan.tripDate"
    private let planItemsKey = "shanghaiDisneyQueue.plan.items"
    private let checklistKey = "shanghaiDisneyQueue.plan.checklist"
    private let defaults = UserDefaults.standard

    static let defaultChecklistTitles: [String] = [
        "身份证/门票",
        "充电宝",
        "雨衣",
        "水杯",
        "防晒霜",
        "纸巾/湿巾"
    ]

    /// Days until the trip, nil when no date is set or the date is in the past.
    var daysUntilTrip: Int? {
        guard let tripDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: tripDate)).day
        guard let days, days >= 0 else { return nil }
        return days
    }

    init() {
        load()
    }

    // MARK: - Plan

    func isInPlan(_ attractionName: String) -> Bool {
        planItems.contains { $0.attractionName == attractionName }
    }

    func addToPlan(attraction: Attraction) {
        guard !isInPlan(attraction.name) else { return }
        planItems.append(PlanItem(attractionName: attraction.name, land: attraction.land))
    }

    func removePlan(at offsets: IndexSet) {
        planItems.remove(atOffsets: offsets)
    }

    func movePlan(from source: IndexSet, to destination: Int) {
        planItems.move(fromOffsets: source, toOffset: destination)
    }

    func togglePlan(_ item: PlanItem) {
        guard let index = planItems.firstIndex(where: { $0.id == item.id }) else { return }
        planItems[index].done.toggle()
    }

    // MARK: - Checklist

    func toggleChecklist(_ item: ChecklistItem) {
        guard let index = checklist.firstIndex(where: { $0.id == item.id }) else { return }
        checklist[index].done.toggle()
    }

    func addChecklist(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        checklist.append(ChecklistItem(title: trimmed))
    }

    func deleteChecklist(at offsets: IndexSet) {
        checklist.remove(atOffsets: offsets)
    }

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func saveTripDate() {
        if let tripDate {
            defaults.set(tripDate, forKey: tripDateKey)
        } else {
            defaults.removeObject(forKey: tripDateKey)
        }
    }

    private func savePlanItems() {
        guard let data = try? JSONEncoder().encode(planItems) else { return }
        defaults.set(data, forKey: planItemsKey)
    }

    private func saveChecklist() {
        guard let data = try? JSONEncoder().encode(checklist) else { return }
        defaults.set(data, forKey: checklistKey)
    }

    private func load() {
        if let date = defaults.object(forKey: tripDateKey) as? Date {
            tripDate = date
        }
        if let data = defaults.data(forKey: planItemsKey),
           let decoded = try? JSONDecoder().decode([PlanItem].self, from: data) {
            planItems = decoded
        }
        if let data = defaults.data(forKey: checklistKey),
           let decoded = try? JSONDecoder().decode([ChecklistItem].self, from: data) {
            checklist = decoded
        } else {
            checklist = Self.defaultChecklistTitles.map { ChecklistItem(title: $0) }
        }
    }
}
