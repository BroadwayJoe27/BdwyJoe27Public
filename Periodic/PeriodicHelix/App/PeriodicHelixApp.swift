import SwiftUI

@main
struct PeriodicHelixApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 860)
        #endif
    }
}
