import Foundation
import RealityKit

/// The 3D table: a root entity holding one tile per element, plus lights and a camera (spec §7).
/// Layout changes morph every tile and the camera over about 0.8 s (spec §6.10).
@MainActor
final class TableScene {
    let root = Entity()
    let camera = Entity()
    private let store: ElementStore
    private let factory: ElementEntityFactory
    /// Index i holds element i + 1.
    private var tiles: [ModelEntity] = []

    private(set) var layout: any TableLayout
    private(set) var coloring: TileColoring
    private(set) var convention: Group3Convention

    private var tileMorph: Morph?
    private var cameraMorph: Morph?
    private var morphTime: Double = 0
    static let cameraMorphDuration = 0.9

    init(store: ElementStore, layout: any TableLayout = QuantumNumberLayout(),
         coloring: TileColoring = .category, convention: Group3Convention = .luLr) {
        self.store = store
        self.layout = layout
        self.coloring = coloring
        self.convention = convention
        factory = ElementEntityFactory(elements: store.elements)
        root.name = "table"

        for element in store.elements {
            let tile = factory.makeEntity(for: element, color: coloring.color(for: element, convention: convention))
            tiles.append(tile)
            root.addChild(tile)
        }
        addLights()
        camera.components.set(PerspectiveCameraComponent(near: 0.1, far: 500, fieldOfViewInDegrees: Self.fieldOfView,
                                                         fieldOfViewOrientation: Self.fieldOfViewOrientation))
        apply(layout: layout)
    }

    // iPhone is usually portrait, so fit the width there; fit the height on the Mac.
    #if os(iOS)
    static let fieldOfView: Float = 50
    static let fieldOfViewOrientation = CameraFieldOfViewOrientation.horizontal
    #else
    static let fieldOfView: Float = 40
    static let fieldOfViewOrientation = CameraFieldOfViewOrientation.vertical
    #endif

    var isMorphing: Bool { tileMorph != nil || cameraMorph != nil }

    // MARK: Layout

    /// Places every tile for `layout` at once, and frames the camera on it.
    func apply(layout: any TableLayout) {
        self.layout = layout
        tileMorph = nil
        cameraMorph = nil
        for (tile, element) in zip(tiles, store.elements) {
            set(tile, to: layout.pose(for: element))
        }
        set(camera, to: cameraPose(for: layout))
    }

    /// Animates every tile, and the camera, from wherever they are now to `layout`.
    /// Calling it again mid-morph starts the new morph from the current, in-between poses.
    func morph(to layout: any TableLayout,
               duration: Double = Morph.defaultDuration, stagger: Double = Morph.defaultStagger) {
        self.layout = layout
        tileMorph = Morph(from: tiles.map(Self.pose(of:)), to: store.elements.map(layout.pose(for:)),
                          duration: duration, stagger: stagger)
        cameraMorph = Morph(from: [Self.pose(of: camera)], to: [cameraPose(for: layout)],
                            duration: Self.cameraMorphDuration, stagger: 0)
        morphTime = 0
    }

    /// Re-frames the camera on the current layout at once, unless a morph is moving it.
    func frameCamera() {
        guard cameraMorph == nil else { return }
        set(camera, to: cameraPose(for: layout))
    }

    /// Advances any running morph. Call once per frame.
    func update(deltaTime: Double) {
        guard isMorphing else { return }
        morphTime += deltaTime
        if let morph = tileMorph {
            for index in tiles.indices {
                set(tiles[index], to: morph.pose(at: index, time: morphTime))
            }
            if morph.isFinished(at: morphTime) { tileMorph = nil }
        }
        if let morph = cameraMorph {
            set(camera, to: morph.pose(at: 0, time: morphTime))
            if morph.isFinished(at: morphTime) { cameraMorph = nil }
        }
    }

    // MARK: Colour

    func apply(coloring: TileColoring) {
        self.coloring = coloring
        for (tile, element) in zip(tiles, store.elements) {
            factory.setColor(coloring.color(for: element, convention: convention), on: tile)
        }
    }

    // MARK: Camera

    /// Width ÷ height of the view, kept up to date by the view so framing fits the window.
    var viewportAspect: Float = 1.4

    /// Tangents of the half field of view, vertically and horizontally, for the current viewport.
    private var halfFieldTangents: (vertical: Float, horizontal: Float) {
        let t = tan(Self.fieldOfView / 2 * .pi / 180)
        return Self.fieldOfViewOrientation == .vertical ? (t, t * viewportAspect) : (t / viewportAspect, t)
    }

    /// Looking at the middle of the layout, far enough back to see every tile.
    /// Flat tables are fitted by width and height; 3D layouts by their bounding sphere.
    func cameraPose(for layout: any TableLayout) -> Pose {
        let points = store.elements.map(layout.position(for:))
        let (tanV, tanH) = halfFieldTangents
        let distance: Float, center: SIMD3<Float>
        if Self.viewDirection(for: layout.id) == [0, 0, 1] {
            let lo = points.reduce(points[0], simd_min), hi = points.reduce(points[0], simd_max)
            center = (lo + hi) / 2
            let margin = TileMetrics.width
            distance = max(((hi.y - lo.y) / 2 + margin) / tanV, ((hi.x - lo.x) / 2 + margin) / tanH) + hi.z
        } else {
            center = points.reduce(SIMD3<Float>.zero, +) / Float(points.count)
            let radius = (points.map { simd_distance($0, center) }.max() ?? 1) + TileMetrics.width
            distance = radius / sin(atan(min(tanV, tanH)))
        }
        let direction = simd_normalize(Self.viewDirection(for: layout.id))
        let probe = Entity()
        probe.look(at: center, from: center + direction * distance, relativeTo: nil)
        return Self.pose(of: probe)
    }

    static func viewDirection(for layoutID: String) -> SIMD3<Float> {
        switch layoutID {
        case "quantum": [0.25, 0.45, 1]
        case "rings": [0.2, 1.3, 1]
        case "helix": [0, 0.22, 1]
        default: [0, 0, 1]
        }
    }

    // MARK: Helpers

    private static func pose(of entity: Entity) -> Pose {
        Pose(position: entity.position, orientation: entity.orientation)
    }

    private func set(_ entity: Entity, to pose: Pose) {
        entity.position = pose.position
        entity.orientation = pose.orientation
    }

    private func addLights() {
        let key = DirectionalLight()
        key.light.intensity = 400
        key.look(at: .zero, from: [6, 10, 12], relativeTo: nil)
        root.addChild(key)
    }
}
