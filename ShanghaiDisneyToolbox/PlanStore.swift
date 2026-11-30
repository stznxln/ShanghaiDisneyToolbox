import Foundation
import SwiftUI

/// Trip plan: today's ordered plan and a packing checklist, scoped per trip.
/// The store keeps ALL trips' items in one persisted array; views filter
/// by `currentTripId` (set by ContentView from TripStore). Items created
/// before multi-trip support have tripId == nil and are migrated to the
/// current trip on first appear (see migrateUnassigned).
final class PlanStore: ObservableObject {
    @Published var planItems: [PlanItem] = [] {
        didSet { savePlanItems() }
    }
    @Published var checklist: [ChecklistItem] = [] {
        didSet { saveChecklist() }
    }

    /// Set by ContentView from TripStore.currentTripId.
    var currentTripId: UUID?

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

    init() {
        load()
    }

    // MARK: - Per-trip views

    /// Items for the given trip. Legacy items with tripId == nil are
    /// included for the current trip until migrateUnassigned runs.
    func planItems(for tripId: UUID?) -> [PlanItem] {
        planItems.filter { $0.tripId == tripId || $0.tripId == nil }
    }

    func checklist(for tripId: UUID?) -> [ChecklistItem] {
        checklist.filter { $0.tripId == tripId || $0.tripId == nil }
    }

    /// One-time migration: give every unassigned item the current trip's id.
    /// Idempotent — after it runs there are no nil tripIds left.
    func migrateUnassigned(to tripId: UUID?) {
        guard let tripId else { return }
        var changed = false
        for index in planItems.indices where planItems[index].tripId == nil {
            planItems[index].tripId = tripId
            changed = true
        }
        for index in checklist.indices where checklist[index].tripId == nil {
            checklist[index].tripId = tripId
            changed = true
        }
        if changed {
            savePlanItems()
            saveChecklist()
        }
    }

    // MARK: - Plan

    func isInPlan(_ attractionName: String) -> Bool {
        planItems(for: currentTripId).contains { $0.attractionName == attractionName }
    }

    func addToPlan(attraction: Attraction) {
        guard !isInPlan(attraction.name) else { return }
        planItems.append(PlanItem(attractionName: attraction.name, land: attraction.land, tripId: currentTripId))
    }

    /// Deletes from the current trip's filtered list (offsets refer to it).
    func removePlan(_ items: [PlanItem], at offsets: IndexSet) {
        let ids = Set(offsets.map { items[$0].id })
        planItems.removeAll { ids.contains($0.id) }
    }

    /// Reorders the current trip's filtered list; items of other trips
    /// keep their place (they stay before the reordered block).
    func movePlan(_ items: [PlanItem], from source: IndexSet, to destination: Int) {
        var reordered = items
        reordered.move(fromOffsets: source, toOffset: destination)
        let reorderedIds = reordered.map(\.id)
        let others = planItems.filter { !reorderedIds.contains($0.id) }
        planItems = others + reordered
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
        checklist.append(ChecklistItem(title: trimmed, tripId: currentTripId))
    }

    func deleteChecklist(_ items: [ChecklistItem], at offsets: IndexSet) {
        let ids = Set(offsets.map { items[$0].id })
        checklist.removeAll { ids.contains($0.id) }
    }

    /// Removes all plan + checklist items of a deleted trip.
    func deleteAllItems(for tripId: UUID) {
        planItems.removeAll { $0.tripId == tripId }
        checklist.removeAll { $0.tripId == tripId }
    }

    // MARK: - iCloud sync

    /// Replaces the plan + checklist items of one trip with the version
    /// received from iCloud. Items of other trips are untouched. (Plan
    /// items and checklist items sync inside their Trip record.)
    func syncReplaceItems(for tripId: UUID, planItems newPlanItems: [PlanItem], checklist newChecklist: [ChecklistItem]) {
        planItems.removeAll { $0.tripId == tripId }
        checklist.removeAll { $0.tripId == tripId }
        planItems.append(contentsOf: newPlanItems)
        checklist.append(contentsOf: newChecklist)
    }

    // MARK: - Persistence (UserDefaults + Codable JSON)

    private func savePlanItems() {
        guard let data = try? JSONEncoder().encode(planItems) else { return }
        defaults.set(data, forKey: planItemsKey)
        CloudSyncManager.shared.markDirty()
    }

    private func saveChecklist() {
        guard let data = try? JSONEncoder().encode(checklist) else { return }
        defaults.set(data, forKey: checklistKey)
        CloudSyncManager.shared.markDirty()
    }

    private func load() {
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
