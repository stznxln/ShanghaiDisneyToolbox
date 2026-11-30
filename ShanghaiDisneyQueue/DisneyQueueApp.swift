import SwiftUI

@main
struct DisneyQueueApp: App {
    @StateObject private var queueStore = QueueStore()
    @StateObject private var collectionStore = CollectionStore()
    @StateObject private var expenseStore = ExpenseStore()
    @StateObject private var planStore = PlanStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(queueStore)
                .environmentObject(collectionStore)
                .environmentObject(expenseStore)
                .environmentObject(planStore)
        }
    }
}
