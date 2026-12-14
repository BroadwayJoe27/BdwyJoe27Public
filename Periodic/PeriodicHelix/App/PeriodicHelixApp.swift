import SwiftUI

@main
struct PeriodicHelixApp: App {
    @State private var model = TableModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 860)
        #endif
        .commands {
            LayoutCommands(model: model)
        }
    }
}
