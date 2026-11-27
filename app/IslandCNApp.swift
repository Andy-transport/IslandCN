import SwiftUI

@main
struct IslandCNApp: App {
    @StateObject private var manager = ActivityManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(manager)
                .preferredColorScheme(.dark)
        }
    }
}
