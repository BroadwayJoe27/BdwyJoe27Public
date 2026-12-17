import RealityKit
import SwiftUI

struct ContentView: View {
    @Bindable var model: TableModel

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
                ToolbarItemGroup(placement: .primaryAction) {
                    ColoringPicker(model: model)
                        .pickerStyle(.menu)
                        .help("Color tiles by category, block or a property")
                    OverlayToggles(model: model)
                }
            }
            .inspector(isPresented: detailsShown) {
                Group {
                    if let element = model.selectedElement {
                        ElementDetailView(element: element, convention: model.convention)
                    }
                }
                .inspectorColumnWidth(min: 260, ideal: 300, max: 400)
            }
            #else
            .sheet(isPresented: detailsShown) {
                Group {
                    if let element = model.selectedElement {
                        ElementDetailView(element: element, convention: model.convention)
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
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

    /// The inspector shows while an element is selected; closing it clears the selection.
    private var detailsShown: Binding<Bool> {
        Binding(get: { model.selectedNumber != nil },
                set: { if !$0 { model.selectedNumber = nil } })
    }
}

/// The RealityView showing the table.
/// Orbit and zoom come from RealityKit's built-in orbit controls (spec §8 says to try them first);
/// they move `scene.camera` itself, so morphs and reset start from wherever the user has turned the view.
struct TableView: View {
    let model: TableModel
    let scene: TableScene
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(scene.root)
            content.add(scene.camera)
            content.cameraTarget = scene.tilesRoot   // orbit around the middle of the table
            model.frameUpdates = content.subscribe(to: SceneEvents.Update.self) { event in
                scene.update(deltaTime: event.deltaTime)
                model.tick(deltaTime: event.deltaTime)
                PerformanceProbe.shared?.frame(deltaTime: event.deltaTime, model: model)
            }
        }
        .realityViewCameraControls(.orbit)
        .simultaneousGesture(resetGesture.exclusively(before: selectGesture))
        #if os(macOS)
        .modifier(ScrollWheelZoom(scene: scene))
        #endif
        .onChange(of: colorScheme, initial: true) { scene.setDark(colorScheme == .dark) }
        .accessibilityHidden(true)
        .overlay { TileAccessibilityLayer(model: model) }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            guard size.width > 0, size.height > 0 else { return }
            scene.viewportDidChange(size: SIMD2(Float(size.width), Float(size.height)))
        }
    }

    /// Double-click or double-tap anywhere resets the view.
    private var resetGesture: some Gesture {
        SpatialTapGesture(count: 2).onEnded { _ in model.resetView() }
    }

    /// Click or tap a tile to select it; tap it again, or empty space, to deselect.
    /// The hit test is done by `TableScene` against the app's own camera (see NOTES.md, Milestone 5).
    private var selectGesture: some Gesture {
        SpatialTapGesture().onEnded { value in
            let number = scene.atomicNumber(at: SIMD2(Float(value.location.x), Float(value.location.y)))
            model.selectedNumber = number == model.selectedNumber ? nil : number
        }
    }
}

#if os(macOS)
/// Scroll-wheel zoom on the Mac (spec §8). The built-in orbit controls zoom on a trackpad pinch but
/// ignore the wheel, so wheel events over the 3D view move the camera toward or away from the table.
private struct ScrollWheelZoom: ViewModifier {
    let scene: TableScene
    @State private var isHovering = false
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onContinuousHover { phase in
                if case .active = phase { isHovering = true } else { isHovering = false }
            }
            .onAppear {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                    guard isHovering else { return event }
                    let lines = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY / 10 : event.scrollingDeltaY
                    MainActor.assumeIsolated { scene.zoom(by: exp(Float(-lines) * 0.08)) }
                    return nil
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}
#endif

#Preview {
    ContentView(model: TableModel())
}
