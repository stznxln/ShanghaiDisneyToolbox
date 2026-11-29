import SwiftUI

@main
struct DisneyQueueApp: App {
    @StateObject private var store = QueueStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
