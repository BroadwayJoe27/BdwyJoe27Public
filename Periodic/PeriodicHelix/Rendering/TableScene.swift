import Foundation
import RealityKit

/// The 3D table: a root entity holding one tile per element, plus lights and a camera (spec §7).
@MainActor
final class TableScene {
    let root = Entity()
    let camera = Entity()
    private let store: ElementStore
    private let factory: ElementEntityFactory
    private var tiles: [Int: ModelEntity] = [:]

    private(set) var layout: any TableLayout
    private(set) var coloring: TileColoring
    private(set) var convention: Group3Convention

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
            tiles[element.number] = tile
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

    /// Places every tile for `layout` at once, and frames the camera on it.
    func apply(layout: any TableLayout) {
        self.layout = layout
        for element in store.elements {
            guard let tile = tiles[element.number] else { continue }
            tile.position = layout.position(for: element)
            tile.orientation = layout.orientation(for: element)
        }
        frameCamera()
    }

    func apply(coloring: TileColoring) {
        self.coloring = coloring
        for element in store.elements {
            if let tile = tiles[element.number] {
                factory.setColor(coloring.color(for: element, convention: convention), on: tile)
            }
        }
    }

    /// Points the camera at the middle of the layout, far enough back to see every tile.
    func frameCamera() {
        let points = store.elements.map(layout.position(for:))
        let center = points.reduce(SIMD3<Float>.zero, +) / Float(points.count)
        let radius = (points.map { simd_distance($0, center) }.max() ?? 1) + TileMetrics.width
        let halfAngle = Self.fieldOfView / 2 * .pi / 180
        let distance = radius / sin(halfAngle)
        let direction = simd_normalize(Self.viewDirection(for: layout.id))
        camera.look(at: center, from: center + direction * distance, relativeTo: nil)
    }

    static func viewDirection(for layoutID: String) -> SIMD3<Float> {
        switch layoutID {
        case "quantum": [0.25, 0.45, 1]
        case "rings": [0.2, 1.3, 1]
        case "helix": [0, 0.22, 1]
        default: [0, 0, 1]
        }
    }

    private func addLights() {
        let key = DirectionalLight()
        key.light.intensity = 400
        key.look(at: .zero, from: [6, 10, 12], relativeTo: nil)
        root.addChild(key)

        let fill = DirectionalLight()
        fill.light.intensity = 0
        fill.look(at: .zero, from: [-8, -4, -6], relativeTo: nil)
        root.addChild(fill)
    }
}
