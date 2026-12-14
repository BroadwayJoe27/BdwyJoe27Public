import SwiftUI

/// Placeholder until Milestone 3 adds the 3D scene: confirms the element data loads.
struct ContentView: View {
    private let status: String = {
        do {
            let store = try ElementStore.bundled()
            return "\(store.elements.count) elements loaded"
        } catch {
            return "Element data failed to load:\n\(error)"
        }
    }()

    var body: some View {
        VStack(spacing: 8) {
            Text("Periodic Helix").font(.largeTitle.bold())
            Text(status).foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
