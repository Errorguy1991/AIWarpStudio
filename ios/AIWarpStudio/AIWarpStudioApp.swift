import SwiftUI

@main
struct AIWarpStudioApp: App {
    @StateObject private var store = StudioStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
