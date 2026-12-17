import CoreGraphics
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

    /// The layout the app opens in.
    static let initialLayout = LayoutKind.flat

    var layoutKind: LayoutKind = TableModel.initialLayout {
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

    /// How tiles are coloured (spec §7): category by default.
    var coloring: TileColoring = .category {
        didSet {
            guard coloring != oldValue else { return }
            scene?.apply(coloring: coloring)
        }
    }

    var showLegend = true

    /// What the legend shows for the current colour mode and layout.
    var legend: LegendContent? {
        guard let store, let scene else { return nil }
        return LegendContent(coloring: coloring, layoutID: layoutKind.makeLayout(convention: convention).id,
                             convention: convention, elements: store.elements, colorizer: scene.colorizer)
    }

    // MARK: Guides and filling path (spec §6.8–6.9)

    var showGuides = true {
        didSet { scene?.setGuides(visible: showGuides) }
    }

    var showFillingPath = false {
        didSet {
            guard showFillingPath != oldValue else { return }
            if !showFillingPath { playback.pause() }
            syncPlayback()
        }
    }

    /// The filling path's current element. Mirrors `playback` so views update only when it changes,
    /// not on every frame.
    private(set) var fillingNumber = 1
    private(set) var isPlaying = false
    var playbackSpeed: Double = 1 {
        didSet { playback.speed = playbackSpeed }
    }
    @ObservationIgnored private var playback = FillingPlayback()

    var fillingElement: Element? { store?.element(number: fillingNumber) }

    func togglePlaying() {
        showFillingPath = true
        playback.togglePlaying()
        syncPlayback()
    }

    func scrubFillingPath(to number: Int) {
        showFillingPath = true
        playback.scrub(to: number)
        syncPlayback()
    }

    func stepFillingPath(by count: Int) {
        showFillingPath = true
        playback.step(by: count)
        syncPlayback()
    }

    /// Where each tile is on screen while the view is still, for `TileAccessibilityLayer`.
    private(set) var tileFrames: [CGRect] = []

    /// Called every frame: moves playback on.
    func tick(deltaTime: Double) {
        if let frames = scene?.settledTileFrames() { tileFrames = frames }
        guard isPlaying else { return }
        playback.advance(by: deltaTime)
        syncPlayback()
    }

    private func syncPlayback() {
        if fillingNumber != playback.z { fillingNumber = playback.z }
        if isPlaying != playback.isPlaying { isPlaying = playback.isPlaying }
        scene?.setFillingPath(current: showFillingPath ? fillingNumber : nil)
    }

    /// Glides the camera back to the layout's default view (⌘0, double-click, double-tap).
    func resetView() {
        scene?.resetCamera()
    }

    init() {
        do {
            let store = try ElementStore.bundled()
            self.store = store
            scene = TableScene(store: store, layout: Self.initialLayout.makeLayout(convention: .luLr))
            loadError = nil
            scene?.setGuides(visible: showGuides)
        } catch {
            store = nil
            scene = nil
            loadError = String(describing: error)
        }
    }
}
