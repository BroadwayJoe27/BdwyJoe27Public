import simd

// Pure geometry: no SwiftUI or RealityKit imports (spec §3).

/// Finds which tile a tap lands on, by casting a ray from the camera through the tap point and
/// testing it against each tile's box. Done in plain maths so it always matches the camera the app
/// draws with, whatever the layout or orbit.
enum TileHitTest {
    /// A ray from the camera through a point in the view.
    /// - Parameters:
    ///   - point: tap position, in points from the view's top-left.
    ///   - viewSize: the view's width and height in points.
    ///   - camera: the camera's world pose (it looks down its local −Z).
    ///   - tanHalfVertical, tanHalfHorizontal: tangents of the half field of view.
    static func ray(through point: SIMD2<Float>, viewSize: SIMD2<Float>, camera: Pose,
                    tanHalfVertical: Float, tanHalfHorizontal: Float) -> (origin: SIMD3<Float>, direction: SIMD3<Float>) {
        let ndcX = 2 * point.x / viewSize.x - 1
        let ndcY = 1 - 2 * point.y / viewSize.y
        let local = SIMD3<Float>(ndcX * tanHalfHorizontal, ndcY * tanHalfVertical, -1)
        return (camera.position, simd_normalize(camera.orientation.act(local)))
    }

    /// The index of the nearest tile the ray hits, or nil.
    /// - Parameters:
    ///   - poses: each tile's world pose.
    ///   - halfExtents: half the tile's width, height and depth, before scaling.
    ///   - scales: each tile's uniform scale (the selected tile is larger).
    static func nearestTile(origin: SIMD3<Float>, direction: SIMD3<Float>, poses: [Pose],
                            halfExtents: SIMD3<Float>, scales: [Float]) -> Int? {
        var best: (index: Int, distance: Float)?
        for (index, pose) in poses.enumerated() {
            let inverse = pose.orientation.inverse
            let o = inverse.act(origin - pose.position)
            let d = inverse.act(direction)
            let half = halfExtents * (index < scales.count ? scales[index] : 1)
            if let t = slab(origin: o, direction: d, half: half), t < (best?.distance ?? .infinity) {
                best = (index, t)
            }
        }
        return best?.index
    }

    /// Distance along the ray to an axis-aligned box centred at the origin, or nil if it misses
    /// or the box is behind the ray.
    static func slab(origin: SIMD3<Float>, direction: SIMD3<Float>, half: SIMD3<Float>) -> Float? {
        var tNear = -Float.infinity, tFar = Float.infinity
        for axis in 0..<3 {
            if abs(direction[axis]) < 1e-9 {
                if abs(origin[axis]) > half[axis] { return nil }
            } else {
                let t1 = (-half[axis] - origin[axis]) / direction[axis]
                let t2 = (half[axis] - origin[axis]) / direction[axis]
                tNear = max(tNear, min(t1, t2))
                tFar = min(tFar, max(t1, t2))
            }
        }
        guard tNear <= tFar, tFar >= 0 else { return nil }
        return max(tNear, 0)
    }

    /// The reverse of `ray`: where a point in the scene is drawn, and how many view points one scene unit
    /// covers at that depth. Nil for anything behind the camera.
    static func project(_ point: SIMD3<Float>, viewSize: SIMD2<Float>, camera: Pose,
                        tanHalfVertical: Float, tanHalfHorizontal: Float) -> (position: SIMD2<Float>, pointsPerUnit: Float)? {
        let local = camera.orientation.inverse.act(point - camera.position)
        let depth = -local.z
        guard depth > 1e-3 else { return nil }
        let x = local.x / (depth * tanHalfHorizontal), y = local.y / (depth * tanHalfVertical)
        return ([(x + 1) / 2 * viewSize.x, (1 - y) / 2 * viewSize.y], viewSize.y / (2 * depth * tanHalfVertical))
    }
}
