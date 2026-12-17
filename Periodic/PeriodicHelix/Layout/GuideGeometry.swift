// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Faint guides drawn behind the tiles (spec §6.9): shell spheres, subshell rings and group rays in the
/// quantum-number model; period rings and group rays in the orbital-ring model; column lines on the helix.
struct GuideSet: Sendable {
    struct Label: Sendable, Equatable {
        let text: String
        let position: SIMD3<Float>
    }

    /// Radii of translucent shell spheres, centred on the origin.
    var sphereRadii: [Float] = []
    /// Thin lines, each a polyline through its points.
    var lines: [[SIMD3<Float>]] = []
    var labels: [Label] = []
}

enum GuideGeometry {
    /// Points per full circle.
    static let circleSegments = 96

    /// Guides for a layout, or nil for the 18- and 32-column tables, which need none.
    static func guides(for layout: any TableLayout) -> GuideSet? {
        switch layout {
        case let quantum as QuantumNumberLayout: quantumGuides(quantum)
        case let rings as OrbitalRingLayout: ringGuides(rings)
        case is HelixLayout: helixGuides()
        case is JanetLayout: janetGuides()
        case let spiral as BenfeyLayout: benfeyGuides(spiral)
        default: nil
        }
    }

    static func quantumGuides(_ layout: QuantumNumberLayout) -> GuideSet {
        var set = GuideSet()
        set.sphereRadii = (1...7).map(layout.radius(forShell:))
        let degrees = Float.pi / 180

        // One ring per subshell, at its latitude on its shell, labelled where its first tile starts.
        for subshell in Aufbau.order {
            let r = layout.radius(forShell: subshell.n)
            let phi = layout.parameters.latitudeDegrees[subshell.l] * degrees
            set.lines.append(circle(radius: r * cos(phi), height: r * sin(phi)))
            let theta = layout.parameters.offsetDegrees[subshell.l] * degrees
            set.labels.append(.init(text: "\(subshell)",
                                    position: Orientation.radial(theta) * (r * cos(phi)) + [0, r * sin(phi) + 0.45, 0]))
        }

        // One ray per (ℓ, k), reaching just past the outermost shell that uses it.
        let outermostShell = Dictionary(Aufbau.order.map { ($0.l, $0.n) }, uniquingKeysWith: max)
        for l in 0..<4 {
            let capacity = 2 * (2 * l + 1)
            let reach = layout.radius(forShell: outermostShell[l] ?? 7)
            for k in 0..<capacity {
                let u = layout.direction(for: AddedElectron(subshell: Subshell(n: l + 1, l: l), k: k))
                set.lines.append([.zero, u * (reach + 0.9)])
                if let group = group(l: l, k: k) {
                    set.labels.append(.init(text: "\(group)", position: u * (reach + 1.5)))
                }
            }
        }
        return set
    }

    /// The group whose members add an electron with this ℓ and k, or nil for the f-block.
    /// (He, 1s k = 1, shares group 2's ray: the same placement as the Janet table.)
    static func group(l: Int, k: Int) -> Int? {
        switch l {
        case 0: 1 + k
        case 1: 13 + k
        case 2: 3 + k
        default: nil
        }
    }

    static func ringGuides(_ layout: OrbitalRingLayout) -> GuideSet {
        var set = GuideSet()
        let outer = layout.ringRadius(period: 7)
        for period in 1...7 {
            set.lines.append(circle(radius: layout.ringRadius(period: period), height: 0))
        }
        for (j, group) in [1, 2, 13, 14, 15, 16, 17, 18].enumerated() {
            let u = Orientation.radial(OrbitalRingLayout.mainGroupAngle(j))
            set.lines.append([.zero, u * (outer + 0.8)])
            set.labels.append(.init(text: "\(group)", position: u * (outer + 1.5)))
        }
        return set
    }

    static func helixGuides() -> GuideSet {
        var set = GuideSet()
        let r = HelixLayout.radius - 0.15
        for column in 0..<ColumnMapping.columnCount {
            let fraction = Float(column) / Float(ColumnMapping.columnCount)
            let u = Orientation.radial(2 * .pi * fraction)
            let bottom = fraction * HelixLayout.pitch - HelixLayout.verticalOffset - 0.6
            let top = (6 + fraction) * HelixLayout.pitch - HelixLayout.verticalOffset + 0.6
            set.lines.append([u * r + [0, bottom, 0], u * r + [0, top, 0]])
        }
        return set
    }

    /// Block names above the blocks, and each row's n + ℓ to the right of it.
    static func janetGuides() -> GuideSet {
        var set = GuideSet()
        // Each block's name goes over its first row: 1s in row 1, 2p in 3, 3d in 5, 4f in 7.
        for l in 0..<4 {
            let middle = Float(JanetLayout.firstColumn[l]) + Float(2 * l) + 0.5
            set.labels.append(.init(text: Subshell.letters[l], position: JanetLayout.position(row: 2 * l + 1, column: middle) + [0, 0.8, 0]))
        }
        set.labels.append(.init(text: "n + ℓ", position: JanetLayout.position(row: 1, column: 32.1) + [0, 0.8, 0]))
        for row in 1...JanetLayout.rowCount {
            set.labels.append(.init(text: "\(row)", position: JanetLayout.position(row: row, column: 32.1)))
        }
        return set
    }

    /// The spiral's own line, passing behind the tiles, and group numbers outside the last turn.
    static func benfeyGuides(_ layout: BenfeyLayout) -> GuideSet {
        var set = GuideSet()
        set.lines = [layout.path().map { [$0.x, $0.y, -0.12] }]
        for (j, group) in [1, 2, 13, 14, 15, 16, 17, 18].enumerated() {
            let spot = layout.mainSpot(period: 7, sweep: layout.sweep(mainColumn: j))
            let p = spot.point + spot.outward * 1.05
            set.labels.append(.init(text: "\(group)", position: [p.x, p.y, 0]))
        }
        return set
    }

    /// A closed horizontal circle, as a polyline whose last point repeats the first.
    static func circle(radius: Float, height: Float) -> [SIMD3<Float>] {
        (0...circleSegments).map { i in
            Orientation.radial(2 * .pi * Float(i) / Float(circleSegments)) * radius + [0, height, 0]
        }
    }
}

/// Builds one mesh of thin square tubes along many polylines, so all of a layout's guide lines,
/// or the whole filling path, draw as a single entity. Pure arrays; the renderer wraps them.
struct TubeMesh: Sendable {
    var positions: [SIMD3<Float>] = []
    var normals: [SIMD3<Float>] = []
    var indices: [UInt32] = []

    init(polylines: [[SIMD3<Float>]], radius: Float) {
        for line in polylines {
            for (a, b) in zip(line, line.dropFirst()) { addSegment(from: a, to: b, radius: radius) }
        }
    }

    /// A four-sided tube from a to b, with flat-shaded sides (4 vertices per side).
    private mutating func addSegment(from a: SIMD3<Float>, to b: SIMD3<Float>, radius: Float) {
        let axis = b - a
        let length = simd_length(axis)
        guard length > 1e-6 else { return }
        let dir = axis / length
        let helper: SIMD3<Float> = abs(dir.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]
        let side1 = simd_normalize(simd_cross(dir, helper))
        let side2 = simd_cross(dir, side1)
        let corners = [side1 + side2, -side1 + side2, -side1 - side2, side1 - side2].map { $0 * radius }
        for i in 0..<4 {
            let c0 = corners[i], c1 = corners[(i + 1) % 4]
            let normal = simd_normalize(c0 + c1)
            let base = UInt32(positions.count)
            positions += [a + c0, a + c1, b + c1, b + c0]
            normals += Array(repeating: normal, count: 4)
            // Wound counter-clockwise seen from outside.
            indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        }
    }

    var isEmpty: Bool { indices.isEmpty }
}
