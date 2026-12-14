import Observation
import RealityKit

/// App state: the loaded elements, the 3D scene and the current layout.
@Observable
@MainActor
final class TableModel {
    /// Why the element data failed to load, if it did. The scene is nil in that case.
    let loadError: String?
    @ObservationIgnored let scene: TableScene?
    /// Keeps the per-frame update that drives morphs alive.
    @ObservationIgnored var frameUpdates: EventSubscription?

    var convention: Group3Convention = .luLr

    var layoutKind: LayoutKind = .quantum {
        didSet {
            guard layoutKind != oldValue else { return }
            scene?.morph(to: layoutKind.makeLayout(convention: convention))
        }
    }

    /// The selected element's atomic number; selecting highlights its tile and opens the details (spec §8).
    var selectedNumber: Int? {
        didSet {
            guard selectedNumber != oldValue else { return }
            scene?.select(selectedNumber)
        }
    }

    var selectedElement: Element? {
        selectedNumber.flatMap { store?.element(number: $0) }
    }

    @ObservationIgnored let store: ElementStore?

    /// Glides the camera back to the layout's default view (⌘0, double-click, double-tap).
    func resetView() {
        scene?.resetCamera()
    }

    init() {
        do {
            let store = try ElementStore.bundled()
            self.store = store
            scene = TableScene(store: store, layout: LayoutKind.quantum.makeLayout(convention: .luLr))
            loadError = nil
        } catch {
            store = nil
            scene = nil
            loadError = String(describing: error)
        }
    }
}
