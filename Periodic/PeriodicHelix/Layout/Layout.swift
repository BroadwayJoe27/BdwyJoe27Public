// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Where every element's tile goes in one arrangement of the table (spec §3).
protocol TableLayout: Sendable {
    var id: String { get }
    var displayName: String { get }
    func position(for element: Element) -> SIMD3<Float>
    /// Rotation of the tile, whose face points along +z before rotating.
    func orientation(for element: Element) -> simd_quatf
}

/// Tile size in scene units. Layout spacing is expressed in tile widths.
enum TileMetrics {
    static let width: Float = 1
    static let height: Float = 1
    static let depth: Float = 0.14
}

/// Angles run so that, seen from outside a ring, columns read left to right:
/// angle θ is at `(sin θ, ·, cos θ)`, with θ = 0 facing the default camera on +z.
enum Orientation {
    static let identity = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)

    /// Turned about the vertical axis so the tile's face points out along angle θ.
    static func yaw(_ theta: Float) -> simd_quatf {
        simd_quatf(angle: theta, axis: [0, 1, 0])
    }

    /// Face along `direction`, keeping the tile's top as close to +y as possible.
    static func facing(_ direction: SIMD3<Float>) -> simd_quatf {
        let z = simd_normalize(direction)
        let x = simd_normalize(simd_cross([0, 1, 0], z))
        let y = simd_cross(z, x)
        return simd_quatf(simd_float3x3(columns: (x, y, z)))
    }

    /// Lying flat, face up, with the tile's top pointing to the centre (readable from outside, above).
    static func flatFacingUp(atAngle theta: Float) -> simd_quatf {
        yaw(theta) * simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
    }

    /// A unit vector in the horizontal plane at angle θ.
    static func radial(_ theta: Float) -> SIMD3<Float> {
        [sin(theta), 0, cos(theta)]
    }
}

extension TableLayout {
    /// The smallest distance between any two tile centres, and which pair it is.
    func closestPair(in elements: [Element]) -> (distance: Float, a: Element, b: Element) {
        let points = elements.map(position(for:))
        var best = (distance: Float.infinity, a: elements[0], b: elements[0])
        for i in points.indices {
            for j in points.indices where j > i {
                let d = simd_distance(points[i], points[j])
                if d < best.distance { best = (d, elements[i], elements[j]) }
            }
        }
        return best
    }
}
