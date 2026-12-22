import Foundation
import RealityKit

/// The 3D table: a root entity holding one tile per element, plus lights and a camera (spec §7).
/// Layout changes morph every tile and the camera over about 0.8 s (spec §6.10).
@MainActor
final class TableScene {
    let root = Entity()
    /// The tiles and light only: what the orbit controls pivot around, without the guide labels.
    let tilesRoot = Entity()
    let camera = Entity()
    private let fillingPath: FillingPathRenderer
    private let guideRenderer = GuideRenderer()
    private let store: ElementStore
    private let factory: ElementEntityFactory
    let colorizer: TileColorizer
    /// Per element: whether it has data for the current colour mode (missing data is drawn faded).
    private var hasData: [Bool]
    /// Index i holds element i + 1.
    private var tiles: [ModelEntity] = []

    private(set) var layout: any TableLayout
    private(set) var coloring: TileColoring
    private(set) var convention: Group3Convention

    private var tileMorph: Morph?
    private var cameraMorph: Morph?
    private var tileMorphTime: Double = 0
    private var cameraMorphTime: Double = 0
    static let cameraMorphDuration = 0.9

    /// The highlighted tile's atomic number, if any.
    private(set) var selectedNumber: Int?
    /// Where the app last put the camera. If the camera is still there, the user hasn't orbited or zoomed.
    private var framedCameraPose: Pose?
    static let selectedScale: Float = 1.15
    static let currentScale: Float = 1.3
    static let dimmedOpacity: Float = 0.15

    /// The filling path's current element, or nil when the path is hidden.
    private(set) var fillingElement: Int?
    private(set) var guidesShown = false

    init(store: ElementStore, layout: any TableLayout = QuantumNumberLayout(),
         coloring: TileColoring = .category, convention: Group3Convention = .luLr) {
        self.store = store
        self.layout = layout
        self.coloring = coloring
        self.convention = convention
        factory = ElementEntityFactory(elements: store.elements)
        colorizer = TileColorizer(elements: store.elements)
        hasData = Array(repeating: true, count: store.elements.count)
        fillingPath = FillingPathRenderer(count: store.elements.count)
        root.name = "table"
        tilesRoot.name = "tiles"
        root.addChild(tilesRoot)
        root.addChild(guideRenderer.entity)
        root.addChild(fillingPath.entity)

        for element in store.elements {
            let tile = factory.makeEntity(for: element, color: colorizer.color(for: element, coloring: coloring, convention: convention).rgb)
            tiles.append(tile)
            tilesRoot.addChild(tile)
        }
        addLights()
        camera.components.set(PerspectiveCameraComponent(near: 0.1, far: 500, fieldOfViewInDegrees: Self.fieldOfView,
                                                         fieldOfViewOrientation: Self.fieldOfViewOrientation))
        apply(layout: layout)
        apply(coloring: coloring)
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
        refreshMarks()
        tileMorph = nil
        cameraMorph = nil
        for (tile, element) in zip(tiles, store.elements) {
            set(tile, to: layout.pose(for: element))
        }
        set(camera, to: cameraPose(for: layout))
        framedCameraPose = Self.pose(of: camera)
        refreshOverlays()
    }

    /// Animates every tile, and the camera, from wherever they are now to `layout`.
    /// Calling it again mid-morph starts the new morph from the current, in-between poses.
    func morph(to layout: any TableLayout,
               duration: Double = Morph.defaultDuration, stagger: Double = Morph.defaultStagger) {
        self.layout = layout
        refreshMarks()
        tileMorph = Morph(from: tiles.map(Self.pose(of:)), to: store.elements.map(layout.pose(for:)),
                          duration: duration, stagger: stagger)
        tileMorphTime = 0
        guideRenderer.show(for: nil)   // guides return once the tiles have arrived
        resetCamera()
    }

    /// Marks the exceptions to the filling order in the layouts that place tiles by it.
    private func refreshMarks() {
        let shown = TileColoring.fillingOrderLayouts.contains(layout.id)
        for tile in tiles { factory.setMark(shown: shown, on: tile) }
    }

    /// Glides the camera back to the default view of the current layout (⌘0, double-click, double-tap).
    func resetCamera() {
        cameraMorph = Morph(from: [Self.pose(of: camera)], to: [cameraPose(for: layout)],
                            duration: Self.cameraMorphDuration, stagger: 0)
        cameraMorphTime = 0
    }

    /// Moves the camera toward (factor < 1) or away from (factor > 1) the middle of the table,
    /// staying between 0.25× and 3× the default framing distance. Used for scroll-wheel zoom on the Mac.
    func zoom(by factor: Float) {
        guard factor.isFinite, factor > 0 else { return }
        cameraMorph = nil
        let center = tilesRoot.visualBounds(relativeTo: nil).center
        let offset = camera.position(relativeTo: nil) - center
        let distance = simd_length(offset)
        guard distance > 1e-3 else { return }
        let framed = simd_distance(cameraPose(for: layout).position, center)
        let target = min(max(distance * factor, framed * 0.25), framed * 3)
        camera.setPosition(center + offset / distance * target, relativeTo: nil)
    }

    /// Re-frames the camera when the view changes shape (window resize, inspector opening), unless
    /// the user has orbited or zoomed away from the default view: then their view is left alone.
    func viewportDidChange(size: SIMD2<Float>) {
        guard size.x > 0, size.y > 0, size != viewportSize else { return }
        viewportSize = size
        let aspect = size.x / size.y
        guard aspect != viewportAspect else { return }
        viewportAspect = aspect
        if cameraMorph != nil {
            resetCamera()   // retarget the running camera move to the new framing
        } else if let framed = framedCameraPose, Self.isClose(Self.pose(of: camera), framed) {
            set(camera, to: cameraPose(for: layout))
            framedCameraPose = Self.pose(of: camera)
        }
    }

    private static func isClose(_ a: Pose, _ b: Pose) -> Bool {
        simd_distance(a.position, b.position) < 1e-3 && abs(abs(simd_dot(a.orientation.vector, b.orientation.vector)) - 1) < 1e-5
    }

    /// Layouts whose guides are still to be built ahead of time, and how long the scene has been still.
    private var guidesToPrepare = LayoutKind.allCases
    private var stillTime = 0.0

    /// Builds one layout's guides at a time while nothing is moving, starting just after launch.
    /// Left until needed, they cost an 80 ms frame on iPhone as the tiles landed.
    private func prepareGuidesWhenStill(deltaTime: Double) {
        guard !guidesToPrepare.isEmpty else { return }
        stillTime = isMorphing ? 0 : stillTime + deltaTime
        guard stillTime > 0.2 else { return }
        stillTime = 0
        guideRenderer.prepare(for: guidesToPrepare.removeFirst().makeLayout(convention: convention))
    }

    /// Advances any running morph. Call once per frame.
    func update(deltaTime: Double) {
        prepareGuidesWhenStill(deltaTime: deltaTime)
        if let morph = tileMorph {
            tileMorphTime += deltaTime
            for index in tiles.indices {
                set(tiles[index], to: morph.pose(at: index, time: tileMorphTime))
            }
            if morph.isFinished(at: tileMorphTime) {
                tileMorph = nil
                refreshGuides()
            }
            if fillingElement != nil { updatePathGeometry() }
        }
        if let morph = cameraMorph {
            cameraMorphTime += deltaTime
            set(camera, to: morph.pose(at: 0, time: cameraMorphTime))
            if morph.isFinished(at: cameraMorphTime) {
                cameraMorph = nil
                framedCameraPose = Self.pose(of: camera)
            }
        }
    }

    // MARK: Selection

    /// The atomic number of the tile drawn at a point in the view (points from its top-left), if any.
    func atomicNumber(at point: SIMD2<Float>) -> Int? {
        let (tanV, tanH) = halfFieldTangents
        let ray = TileHitTest.ray(through: point, viewSize: viewportSize, camera: Self.pose(of: camera),
                                  tanHalfVertical: tanV, tanHalfHorizontal: tanH)
        let half = SIMD3(TileMetrics.width, TileMetrics.height, TileMetrics.depth) / 2
        return TileHitTest.nearestTile(origin: ray.origin, direction: ray.direction,
                                       poses: tiles.map(Self.pose(of:)), halfExtents: half,
                                       scales: tiles.map(\.scale.x)).map { $0 + 1 }
    }

    /// Where each tile is drawn in the view (points from its top-left), for the accessibility elements.
    /// Returns nil unless the picture has come to rest somewhere new since the last call that returned one,
    /// so it costs next to nothing to call every frame.
    func settledTileFrames() -> [CGRect]? {
        let pose = Self.pose(of: camera)
        let view = (pose: pose, size: viewportSize, layoutID: layout.id)
        defer { lastView = view }
        guard !isMorphing, let last = lastView, last == view else { return nil }
        if let reported = reportedView, reported == view { return nil }
        reportedView = view
        let (tanV, tanH) = halfFieldTangents
        return tiles.map { tile in
            guard let point = TileHitTest.project(tile.position, viewSize: viewportSize, camera: pose,
                                                  tanHalfVertical: tanV, tanHalfHorizontal: tanH) else { return .zero }
            let side = CGFloat(TileMetrics.width * point.pointsPerUnit)
            return CGRect(x: CGFloat(point.position.x) - side / 2, y: CGFloat(point.position.y) - side / 2,
                          width: side, height: side)
        }
    }
    private var lastView: (pose: Pose, size: SIMD2<Float>, layoutID: String)?
    private var reportedView: (pose: Pose, size: SIMD2<Float>, layoutID: String)?

    /// Highlights one tile (scale 1.15 and an accent edge), or none.
    func select(_ number: Int?) {
        let old = selectedNumber
        if let old, tiles.indices.contains(old - 1) {
            factory.removeHighlight(from: tiles[old - 1])
        }
        selectedNumber = number
        if let number, tiles.indices.contains(number - 1) {
            factory.addHighlight(to: tiles[number - 1])
        }
        for changed in [old, number].compactMap({ $0 }) { refreshScale(of: changed) }
    }

    private func refreshScale(of number: Int) {
        guard tiles.indices.contains(number - 1) else { return }
        let scale = number == fillingElement ? Self.currentScale : number == selectedNumber ? Self.selectedScale : 1
        tiles[number - 1].scale = SIMD3(repeating: scale)
    }

    // MARK: Filling path and guides

    /// Shows the filling path up to element `z` (nil hides it): the tube runs from H to the current
    /// element, which is enlarged, and later elements fade back.
    func setFillingPath(current z: Int?) {
        let previous = fillingElement
        fillingElement = z
        fillingPath.entity.isEnabled = z != nil
        if previous == nil || z == nil {
            for number in 1...tiles.count { refreshOpacity(of: number) }
        } else if let z, let previous, previous != z {
            for number in min(previous, z)...max(previous, z) { refreshOpacity(of: number) }
        }
        for number in [previous, z].compactMap({ $0 }) { refreshScale(of: number) }
        if z != nil { updatePathGeometry() }
    }

    /// A tile fades if the filling path hasn't reached it yet, or if it has no data in a property mode.
    private func refreshOpacity(of number: Int) {
        let index = number - 1
        guard tiles.indices.contains(index) else { return }
        var opacity: Float = hasData[index] ? 1 : TileColoring.noDataOpacity
        if let z = fillingElement, number > z { opacity *= Self.dimmedOpacity }
        if opacity < 1 {
            tiles[index].components.set(OpacityComponent(opacity: opacity))
        } else {
            tiles[index].components.remove(OpacityComponent.self)
        }
    }

    private func updatePathGeometry() {
        guard let z = fillingElement else { return }
        fillingPath.update(positions: tiles.map(\.position), current: z)
    }

    func setGuides(visible: Bool) {
        guidesShown = visible
        refreshGuides()
    }

    private func refreshGuides() {
        guideRenderer.show(for: guidesShown && tileMorph == nil ? layout : nil)
    }

    private func refreshOverlays() {
        refreshGuides()
        updatePathGeometry()
    }

    // MARK: Colour

    /// Whether the scene is drawn for a dark background.
    private(set) var isDark = false

    func setDark(_ dark: Bool) {
        guard dark != isDark else { return }
        isDark = dark
        guideRenderer.setDark(dark)
        guidesToPrepare = LayoutKind.allCases   // the old ones were dropped with their colours
        refreshGuides()
        apply(coloring: coloring)
    }

    /// Recolours every tile for a mode (spec §7). Elements with no data for a property turn grey and fade.
    func apply(coloring: TileColoring) {
        self.coloring = coloring
        for (index, element) in store.elements.enumerated() {
            let (rgb, known) = colorizer.color(for: element, coloring: coloring, convention: convention)
            factory.setColor(known ? rgb : TileColoring.noDataColor(dark: isDark), on: tiles[index])
            if hasData[index] != known {
                hasData[index] = known
                refreshOpacity(of: index + 1)
            }
        }
    }

    // MARK: Camera

    /// Width ÷ height of the view, kept up to date by the view so framing fits the window.
    private(set) var viewportAspect: Float = 1.4
    /// The view's size in points, for turning taps into rays.
    private(set) var viewportSize: SIMD2<Float> = [1400, 1000]

    /// Tangents of the half field of view, vertically and horizontally, for the current viewport.
    private var halfFieldTangents: (vertical: Float, horizontal: Float) {
        let t = tan(Self.fieldOfView / 2 * .pi / 180)
        return Self.fieldOfViewOrientation == .vertical ? (t, t * viewportAspect) : (t / viewportAspect, t)
    }

    /// Looking at the middle of the layout, far enough back to see every tile.
    /// Flat tables are fitted by width and height; 3D layouts by a sphere around the bounding-box middle.
    func cameraPose(for layout: any TableLayout) -> Pose {
        let points = store.elements.map(layout.position(for:))
        let (tanV, tanH) = halfFieldTangents
        // Aim at the middle of the bounding box: the same point the orbit controls pivot around.
        let lo = points.reduce(points[0], simd_min), hi = points.reduce(points[0], simd_max)
        let center = (lo + hi) / 2
        let distance: Float
        if Self.viewDirection(for: layout.id) == [0, 0, 1] {
            // Labels run along the edge of the left-step table and the spiral.
            let margin = layout.id == "janet" || layout.id == "benfey" ? 2 : TileMetrics.width
            distance = max(((hi.y - lo.y) / 2 + margin) / tanV, ((hi.x - lo.x) / 2 + margin) / tanH) + hi.z
        } else {
            // The orbital models have group numbers outside the outermost tiles.
            let margin = layout.id == "quantum" || layout.id == "rings" ? 1.8 : TileMetrics.width
            let radius = (points.map { simd_distance($0, center) }.max() ?? 1) + margin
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
