import RealityKit
import SwiftUI

struct ContentView: View {
    let model: TableModel

    var body: some View {
        if let scene = model.scene {
            ZStack {
                TableView(model: model, scene: scene)
                    #if os(iOS)
                    .ignoresSafeArea()
                    #endif
                ControlsView(model: model)
            }
            #if os(macOS)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    LayoutPicker(model: model)
                }
            }
            #endif
        } else {
            VStack(spacing: 8) {
                Text("Periodic Helix").font(.largeTitle.bold())
                Text(model.loadError ?? "Element data failed to load").foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}

/// The RealityView showing the table.
struct TableView: View {
    let model: TableModel
    let scene: TableScene

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(scene.root)
            content.add(scene.camera)
            model.frameUpdates = content.subscribe(to: SceneEvents.Update.self) { event in
                scene.update(deltaTime: event.deltaTime)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            guard size.width > 0, size.height > 0 else { return }
            scene.viewportAspect = Float(size.width / size.height)
            scene.frameCamera()
        }
    }
}

#Preview {
    ContentView(model: TableModel())
}
