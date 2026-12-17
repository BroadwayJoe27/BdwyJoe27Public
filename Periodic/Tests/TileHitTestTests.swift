import simd
import Testing
@testable import PeriodicHelix

/// Tap-to-select (spec §8): rays from the camera find the tile drawn under the tap.
@Suite struct TileHitTestTests {
    let half = SIMD3<Float>(0.5, 0.5, 0.07)
    let camera = Pose(position: [0, 0, 10], orientation: simd_quatf(angle: 0, axis: [0, 1, 0]))

    @Test func centreOfTheViewLooksStraightAhead() {
        let ray = TileHitTest.ray(through: [200, 100], viewSize: [400, 200], camera: camera,
                                  tanHalfVertical: 0.5, tanHalfHorizontal: 1)
        #expect(simd_distance(ray.direction, [0, 0, -1]) < 1e-6)
        let corner = TileHitTest.ray(through: [400, 0], viewSize: [400, 200], camera: camera,
                                     tanHalfVertical: 0.5, tanHalfHorizontal: 1)
        #expect(simd_distance(corner.direction, simd_normalize([1, 0.5, -1])) < 1e-6)   // top right
    }

    @Test func picksTheNearestTileAlongTheRay() {
        let identity = simd_quatf(angle: 0, axis: [0, 1, 0])
        let poses = [Pose(position: [0, 0, 0], orientation: identity),     // behind
                     Pose(position: [0, 0, 3], orientation: identity),     // in front
                     Pose(position: [5, 0, 3], orientation: identity)]     // off to the side
        let hit = TileHitTest.nearestTile(origin: [0, 0, 10], direction: [0, 0, -1], poses: poses,
                                          halfExtents: half, scales: [1, 1, 1])
        #expect(hit == 1)
        #expect(TileHitTest.nearestTile(origin: [0, 3, 10], direction: [0, 0, -1], poses: poses,
                                        halfExtents: half, scales: [1, 1, 1]) == nil)
    }

    @Test func respectsRotationAndScale() {
        // A tile turned 90° about y shows only its thin edge to a ray along −z.
        let turned = Pose(position: [0, 0, 0], orientation: simd_quatf(angle: .pi / 2, axis: [0, 1, 0]))
        #expect(TileHitTest.nearestTile(origin: [0.3, 0, 10], direction: [0, 0, -1], poses: [turned],
                                        halfExtents: half, scales: [1]) == nil)
        let flat = Pose(position: [0, 0, 0], orientation: simd_quatf(angle: 0, axis: [0, 1, 0]))
        #expect(TileHitTest.nearestTile(origin: [0.55, 0, 10], direction: [0, 0, -1], poses: [flat],
                                        halfExtents: half, scales: [1]) == nil)
        #expect(TileHitTest.nearestTile(origin: [0.55, 0, 10], direction: [0, 0, -1], poses: [flat],
                                        halfExtents: half, scales: [1.15]) == 0)
    }

    @Test func everyFlatTableTileCanBeHitThroughItsCentre() {
        let elements = try! ElementStore.bundled().elements
        let layout = FlatTableLayout()
        let poses = elements.map(layout.pose(for:))
        let full = SIMD3(TileMetrics.width, TileMetrics.height, TileMetrics.depth) / 2
        for (i, pose) in poses.enumerated() {
            let hit = TileHitTest.nearestTile(origin: pose.position + [0, 0, 20], direction: [0, 0, -1],
                                              poses: poses, halfExtents: full, scales: [])
            #expect(hit == i)
        }
    }

    @Test func projectionUndoesTheRay() {
        let turned = Pose(position: [3, 4, 12], orientation: simd_quatf(angle: 0.3, axis: simd_normalize([1, 2, 0])))
        for tap in [SIMD2<Float>(200, 100), [37, 161], [390, 5]] {
            let ray = TileHitTest.ray(through: tap, viewSize: [400, 200], camera: turned,
                                      tanHalfVertical: 0.5, tanHalfHorizontal: 1)
            let back = TileHitTest.project(ray.origin + ray.direction * 7, viewSize: [400, 200], camera: turned,
                                           tanHalfVertical: 0.5, tanHalfHorizontal: 1)
            #expect(back != nil && simd_distance(back!.position, tap) < 0.01)
            #expect(TileHitTest.project(ray.origin - ray.direction * 7, viewSize: [400, 200], camera: turned,
                                        tanHalfVertical: 0.5, tanHalfHorizontal: 1) == nil)   // behind the camera
        }
    }
}
