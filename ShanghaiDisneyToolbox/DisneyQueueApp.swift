import SwiftUI

@main
struct DisneyQueueApp: App {
    @StateObject private var tripStore = TripStore()
    @StateObject private var queueStore = QueueStore()
    @StateObject private var collectionStore = CollectionStore()
    @StateObject private var expenseStore = ExpenseStore()
    @StateObject private var planStore = PlanStore()
    @StateObject private var passStore = PassStore()
    @StateObject private var syncManager = CloudSyncManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tripStore)
                .environmentObject(queueStore)
                .environmentObject(collectionStore)
                .environmentObject(expenseStore)
                .environmentObject(planStore)
                .environmentObject(passStore)
                .environmentObject(syncManager)
        }
    }
}
