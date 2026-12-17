import Foundation
import simd
import Testing
@testable import PeriodicHelix

/// Spec §10 tests 3, 4, 5, 7 and 9.
@Suite struct LayoutTests {
    let elements = try! ElementStore.bundled().elements

    static let allLayouts: [any TableLayout] = Group3Convention.allCases.flatMap { convention -> [any TableLayout] in
        [HelixLayout(convention: convention), LongFormLayout(convention: convention), FlatTableLayout(convention: convention),
         OrbitalRingLayout(convention: convention), BenfeyLayout(convention: convention)]
    } + [QuantumNumberLayout(), JanetLayout()]

    private func angleDifference(_ a: Float, _ b: Float) -> Float {
        let d = abs(a - b).truncatingRemainder(dividingBy: 2 * .pi)
        return min(d, 2 * .pi - d)
    }

    // MARK: Test 3: helix groups are vertical lines

    @Test(arguments: Group3Convention.allCases)
    func helixGroupsShareAnAngle(convention: Group3Convention) {
        let helix = HelixLayout(convention: convention)
        let byColumn = Dictionary(grouping: elements) { ColumnMapping.cell(for: $0, convention: convention).column }
        // Groups 1, 2, 13–18 and the d-block columns (groups 3–12).
        for column in Array(0...1) + Array(16...31) {
            let members = byColumn[column] ?? []
            #expect(members.count >= 2, "column \(column)")
            let angles = members.map { atan2(helix.position(for: $0).x, helix.position(for: $0).z) }
            for angle in angles {
                #expect(angleDifference(angle, angles[0]) < 1e-4, "column \(column)")
            }
        }
    }

    @Test func helixTilesFaceOutward() {
        let helix = HelixLayout()
        for e in elements {
            let p = helix.position(for: e)
            let normal = helix.orientation(for: e).act([0, 0, 1])
            let outward = simd_normalize(SIMD3(p.x, 0, p.z))
            #expect(simd_dot(normal, outward) > 0.9999, "\(e.symbol)")
        }
    }

    // MARK: Test 4: no collisions in any layout

    @Test func noTwoTilesAreTooClose() {
        for layout in Self.allLayouts {
            let closest = layout.closestPair(in: elements)
            #expect(closest.distance >= 0.9 * TileMetrics.width,
                    "\(layout.displayName) \(Self.conventionName(layout)): \(closest.a.symbol)–\(closest.b.symbol) at \(closest.distance)")
        }
    }

    // MARK: Test 5: helix height rises with atomic number

    @Test func helixHeightRisesWithAtomicNumber() {
        let helix = HelixLayout(convention: .luLr)
        let heights = elements.map { helix.position(for: $0).y }
        for i in heights.indices.dropFirst() {
            #expect(heights[i] > heights[i - 1], "\(elements[i - 1].symbol) → \(elements[i].symbol)")
        }
    }

    @Test func helixHeightUnderLaAcDropsOnlyAfterLaAndAc() {
        // La and Ac move to column 16, so Ce and Th (column 2) sit lower. Expected, not a bug.
        let helix = HelixLayout(convention: .laAc)
        let drops = elements.indices.dropFirst().filter { helix.position(for: elements[$0]).y <= helix.position(for: elements[$0 - 1]).y }
        #expect(drops.map { elements[$0].symbol } == ["Ce", "Th"])
    }

    // MARK: Test 7: quantum-number groups are rays

    @Test func quantumNumberGroupsAreRays() {
        let layout = QuantumNumberLayout()
        // Group from the data file, except He, which the model puts with group 2.
        let groups = Dictionary(grouping: elements.filter { $0.group != nil }) { $0.number == 2 ? 2 : $0.group! }
        #expect(groups.count == 18)
        for (group, members) in groups {
            let sorted = members.sorted { $0.number < $1.number }
            let directions = sorted.map { simd_normalize(layout.position(for: $0)) }
            for d in directions {
                #expect(simd_distance(d, directions[0]) < 1e-5, "group \(group)")
            }
            let radii = sorted.map { simd_length(layout.position(for: $0)) }
            for i in radii.indices.dropFirst() {
                #expect(radii[i] > radii[i - 1], "group \(group): \(sorted[i].symbol)")
            }
        }
        let helium = elements[1], beryllium = elements[3]
        #expect(simd_distance(simd_normalize(layout.position(for: helium)), simd_normalize(layout.position(for: beryllium))) < 1e-5)
    }

    @Test func quantumNumberShellsAreSpheres() {
        let layout = QuantumNumberLayout()
        for e in elements {
            let n = Aufbau.addedElectron(atomicNumber: e.number).n
            #expect(abs(simd_length(layout.position(for: e)) - Float(n) * layout.parameters.shellSpacing) < 1e-4)
            let normal = layout.orientation(for: e).act([0, 0, 1])
            #expect(simd_dot(normal, simd_normalize(layout.position(for: e))) > 0.9999, "\(e.symbol) faces outward")
        }
    }

    @Test func quantumNumberModelPutsThe3dInsideThe4s() {
        let layout = QuantumNumberLayout()
        let r = { (z: Int) in simd_length(layout.position(for: self.elements[z - 1])) }
        #expect(r(21) < r(20))   // Sc (3d) is closer to the centre than Ca (4s)
        #expect(r(57) < r(56))   // La (4f) inside Ba (6s)
    }

    // MARK: Test 9: orbital-ring arcs are evenly spaced

    @Test(arguments: Group3Convention.allCases)
    func ribbonTilesAreEvenlySpacedByArcLength(convention: Group3Convention) {
        let layout = OrbitalRingLayout(convention: convention)
        let ribbons: [(Int, OrbitalRingLayout.Ribbon, Int)] = [(4, .d, 10), (5, .d, 10), (6, .d, 10), (7, .d, 10), (6, .f, 14), (7, .f, 14)]
        for (period, ribbon, count) in ribbons {
            let curve = layout.curve(period: period, ribbon: ribbon)
            let ts = [0.0] + layout.ribbonSamples(period: period, ribbon: ribbon).map(\.t) + [1.0]
            #expect(ts.count == count + 2)
            let gaps = zip(ts, ts.dropFirst()).map { ArcSampler.length(from: $0, to: $1, resolution: 4000, curve: curve) }
            let mean = gaps.reduce(0, +) / Double(gaps.count)
            for gap in gaps {
                #expect(abs(gap - mean) / mean < 0.05, "period \(period) \(ribbon): gap \(gap) vs mean \(mean)")
            }
        }
    }

    @Test func ringModelPlacesBlocksWhereTheSpecSays() {
        let layout = OrbitalRingLayout()
        let element = { (s: String) in self.elements.first { $0.symbol == s }! }
        #expect(abs(layout.position(for: element("Fe")).y) > 1)           // d arches up
        #expect(layout.position(for: element("Fe")).y > 0)
        #expect(layout.position(for: element("Gd")).y < 0)                // f arches down
        #expect(layout.position(for: element("Na")).y == 0)               // main groups lie in the plane
        let up = layout.orientation(for: element("Na")).act([0, 0, 1])
        #expect(simd_distance(up, [0, 1, 0]) < 1e-5)                      // and face up
        // Group 1 and group 18 are rays.
        for group in [1, 18] {
            let angles = elements.filter { $0.group == group }.map { atan2(layout.position(for: $0).x, layout.position(for: $0).z) }
            for a in angles { #expect(angleDifference(a, angles[0]) < 1e-5) }
        }
    }

    // MARK: Milestone 9: Janet and Benfey

    @Test func janetRowsFollowTheFillingOrder() {
        let cell = { (s: String) in JanetLayout.cell(forAtomicNumber: self.elements.first { $0.symbol == s }!.number) }
        #expect(cell("He") == (1, 31) && cell("Be") == (2, 31))        // He above Be
        #expect(cell("Sc") == (5, 14) && cell("La") == (7, 0) && cell("Lu") == (7, 14) && cell("Og") == (8, 29))
        // Read left to right, top to bottom, the elements come in order of atomic number.
        let cells = elements.map { JanetLayout.cell(forAtomicNumber: $0.number) }
        for (a, b) in zip(cells, cells.dropFirst()) { #expect(a < b) }
        #expect(Set(cells.map { $0.row * 100 + $0.column }).count == 118)
        #expect(Set(cells.map(\.row)) == Set(1...8))
    }

    @Test(arguments: Group3Convention.allCases)
    func spiralTilesDoNotOverlap(convention: Group3Convention) {
        let layout = BenfeyLayout(convention: convention)
        let tiles = elements.map { (e: $0, p: layout.position(for: $0), x: layout.orientation(for: $0).act([1, 0, 0]), y: layout.orientation(for: $0).act([0, 1, 0])) }
        for (i, a) in tiles.enumerated() {
            for b in tiles[(i + 1)...] where simd_distance(a.p, b.p) < 1.5 {
                // Two squares are apart if some edge direction separates them.
                let apart = [a.x, a.y, b.x, b.y].contains { axis in
                    let reach = [a.x, a.y, b.x, b.y].reduce(Float(0)) { $0 + abs(simd_dot($1, axis)) / 2 }
                    return abs(simd_dot(a.p - b.p, axis)) >= reach * 0.99
                }
                #expect(apart, "\(convention) \(a.e.symbol)–\(b.e.symbol) at \(simd_distance(a.p, b.p))")
            }
        }
    }

    @Test func spiralIsOneLineWithMainGroupsOnRays() {
        let layout = BenfeyLayout()
        #expect(simd_length(layout.position(for: elements[0])) == 0)   // H at the centre
        for group in [1, 2, 13, 14, 15, 16, 17, 18] {
            let members = elements.filter { $0.group == group && $0.number > 1 }.map(layout.position(for:))
            for p in members { #expect(simd_distance(simd_normalize(p), simd_normalize(members[0])) < 1e-5, "group \(group)") }
            for (a, b) in zip(members, members.dropFirst()) { #expect(simd_length(b) > simd_length(a)) }
        }
        // The line has no jumps, and every tile sits on it.
        let path = layout.path()
        for (a, b) in zip(path, path.dropFirst()) { #expect(simd_distance(a, b) < 0.75) }
        for e in elements {
            let p = layout.spot(for: e).point
            #expect(path.contains { simd_distance($0, p) < 0.4 }, "\(e.symbol)")
            #expect(layout.orientation(for: e).act([0, 1, 0]).y > 0.707, "\(e.symbol) is within 45° of upright")
        }
    }

    // MARK: Milestone 2 report

    static func conventionName(_ layout: any TableLayout) -> String {
        switch layout {
        case let l as HelixLayout: l.convention.rawValue
        case let l as LongFormLayout: l.convention.rawValue
        case let l as FlatTableLayout: l.convention.rawValue
        case let l as OrbitalRingLayout: l.convention.rawValue
        case let l as BenfeyLayout: l.convention.rawValue
        default: "(ignores convention)"
        }
    }

    @Test func reportGeometry() {
        var lines = ["", "MILESTONE 2 GEOMETRY REPORT",
                     "Quantum numbers: \(QuantumNumberLayout.Parameters())",
                     "Orbital rings:   \(OrbitalRingLayout.Parameters())",
                     "Helix: radius \(HelixLayout.radius), pitch \(HelixLayout.pitch); flat tables: slot \(TableSpacing.slot), row \(TableSpacing.pitch)"]
        for layout in Self.allLayouts {
            let c = layout.closestPair(in: elements)
            lines.append(String(format: "  %-16@ %-21@ closest %.3f (%@–%@)", layout.displayName, Self.conventionName(layout), c.distance, c.a.symbol, c.b.symbol))
        }
        print(lines.joined(separator: "\nREPORT "))
    }
}
