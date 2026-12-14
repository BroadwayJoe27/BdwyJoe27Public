import RealityKit
import SwiftUI

struct ContentView: View {
    let store: ElementStore?
    let loadError: String?

    init() {
        do {
            store = try ElementStore.bundled()
            loadError = nil
        } catch {
            store = nil
            loadError = String(describing: error)
        }
    }

    var body: some View {
        if let store {
            TableView(store: store)
                .ignoresSafeArea()
        } else {
            VStack(spacing: 8) {
                Text("Periodic Helix").font(.largeTitle.bold())
                Text(loadError ?? "Element data failed to load").foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}

/// The RealityView showing the table (Milestone 3: the quantum-number model, static).
struct TableView: View {
    let store: ElementStore

    var body: some View {
        RealityView { content in
            let scene = TableScene(store: store)
            content.camera = .virtual
            content.add(scene.root)
            content.add(scene.camera)
        }
    }
}

#Preview {
    ContentView()
}
