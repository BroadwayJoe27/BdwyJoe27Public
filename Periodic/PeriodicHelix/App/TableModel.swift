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

    init() {
        do {
            scene = TableScene(store: try ElementStore.bundled(), layout: LayoutKind.quantum.makeLayout(convention: .luLr))
            loadError = nil
        } catch {
            scene = nil
            loadError = String(describing: error)
        }
    }
}
