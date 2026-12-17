// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import Foundation
import simd

/// A flat spiral after Theodor Benfey's 1964 design: the elements run clockwise in one unbroken line from H at
/// the centre. Main groups are rays from the centre; the d- and f-blocks swing out on two "peninsulas",
/// each period wrapping around the one before.
///
/// Every peninsula path is the same narrow rectangle grown outward by one row per period, so nested
/// rows stay one step apart and their corners round off as they grow.
struct BenfeyLayout: TableLayout {
    var convention: Group3Convention = .luLr

    let id = "benfey"
    let displayName = "Benfey spiral"

    struct Parameters: Sendable {
        /// Distance between neighbouring turns, and between the two sides of the innermost peninsula rows.
        /// Below about 1.305, turned tiles overlap at the corners where the first wrapped row bends (Pu–Am).
        var step: Float = 1.31
        /// Radius of period 2 where it starts, at group 1.
        var secondTurnRadius: Float = 2.3
        /// Angle between neighbouring main groups.
        var sectorDegrees: Float = 32
        /// Directions, clockwise from straight up: group 1, then the peninsulas' centre lines.
        var startDegrees: Float = -14
        var fDegrees: Float = 45
        var dDegrees: Float = 104
    }
    var parameters = Parameters()

    enum Peninsula: CaseIterable, Sendable {
        case f, d
        var count: Int { self == .f ? 14 : 10 }
        /// The first period that has it.
        var firstPeriod: Int { self == .f ? 6 : 4 }
        var firstColumn: Int { self == .f ? 2 : 16 }
    }

    /// A spot on the spiral: where, and which way the line's outer side faces.
    struct Spot: Sendable {
        var point: SIMD2<Float>
        var outward: SIMD2<Float>
    }

    // MARK: The spiral

    /// Unit vector at an angle measured clockwise from straight up.
    static func direction(degrees: Float) -> SIMD2<Float> {
        let a = degrees * .pi / 180
        return [sin(a), cos(a)]
    }

    /// Degrees past group 1 of main-group column 0–7 (groups 1, 2, 13–18).
    func sweep(mainColumn j: Int) -> Float {
        j < 2 ? Float(j) * parameters.sectorDegrees : 360 - Float(8 - j) * parameters.sectorDegrees
    }

    /// The spiral's radius in a period, `sweep` degrees past group 1. It gains one step per turn.
    func radius(period: Int, sweep: Float) -> Float {
        let steady = parameters.secondTurnRadius + parameters.step * (Float(period - 2) + sweep / 360)
        // The first turn winds out from the centre, where H is, to meet the second.
        return period == 1 ? steady * sweep / 360 : steady
    }

    func mainSpot(period: Int, sweep: Float) -> Spot {
        let u = Self.direction(degrees: parameters.startDegrees + sweep)
        return Spot(point: u * radius(period: period, sweep: sweep), outward: u)
    }

    // MARK: Peninsulas

    /// How far past group 1 a peninsula's centre line is.
    private func sweep(_ peninsula: Peninsula) -> Float {
        (peninsula == .f ? parameters.fDegrees : parameters.dDegrees) - parameters.startDegrees
    }

    /// Distance from the centre to the first tile of a period's row, along the peninsula.
    private func base(_ peninsula: Peninsula, period: Int) -> Float {
        let r = radius(period: period, sweep: sweep(peninsula)) + 0.25
        let w = halfWidth(peninsula, period: period)
        return (r * r - w * w).squareRoot()
    }

    private func halfWidth(_ peninsula: Peninsula, period: Int) -> Float {
        parameters.step * (0.5 + Float(period - peninsula.firstPeriod))
    }

    /// The corners' distance from the centre: just far enough for the innermost row, two tiles abreast.
    private func corner(_ peninsula: Peninsula) -> Float {
        base(peninsula, period: peninsula.firstPeriod) + Float(peninsula.count / 2 - 1) * parameters.step
    }

    /// The length of a period's row, from its first tile round to its last.
    func length(_ peninsula: Peninsula, period: Int) -> Float {
        let turn = parameters.step * Float(period - peninsula.firstPeriod)
        return 2 * (corner(peninsula) - base(peninsula, period: period)) + .pi * turn + parameters.step
    }

    /// The spot a distance along a period's row: out along one side, round the end, back along the other.
    func spot(_ peninsula: Peninsula, period: Int, distance: Float) -> Spot {
        let total = length(peninsula, period: period)
        let returning = distance > total / 2
        let s = returning ? total - distance : distance
        let side = corner(peninsula) - base(peninsula, period: period)
        let turn = parameters.step * Float(period - peninsula.firstPeriod)
        let half = parameters.step / 2
        // Local frame: `along` away from the centre, `across` to the outgoing side.
        var along: Float, across: Float, normal: SIMD2<Float>
        if s <= side {
            along = base(peninsula, period: period) + s
            across = half + turn
            normal = [0, 1]
        } else if s < side + .pi / 2 * turn {
            let a = (s - side) / turn
            normal = [sin(a), cos(a)]
            along = corner(peninsula) + turn * normal.x
            across = half + turn * normal.y
        } else {
            along = corner(peninsula) + turn
            across = half - (s - side - .pi / 2 * turn)
            normal = [1, 0]
        }
        if returning {
            across = -across
            normal.y = -normal.y
        }
        let u = Self.direction(degrees: parameters.startDegrees + sweep(peninsula))
        let v = SIMD2<Float>(-u.y, u.x)   // anticlockwise: the side the spiral arrives from
        return Spot(point: u * along + v * across, outward: u * normal.x + v * normal.y)
    }

    // MARK: Elements

    func spot(for element: Element) -> Spot {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        for peninsula in Peninsula.allCases {
            let k = cell.column - peninsula.firstColumn
            if (0..<peninsula.count).contains(k) {
                let spacing = length(peninsula, period: cell.period) / Float(peninsula.count - 1)
                return spot(peninsula, period: cell.period, distance: Float(k) * spacing)
            }
        }
        let j = cell.column < 2 ? cell.column : cell.column - 24
        return mainSpot(period: cell.period, sweep: sweep(mainColumn: j))
    }

    func position(for element: Element) -> SIMD3<Float> {
        let p = spot(for: element).point
        return [p.x, p.y, 0]
    }

    /// Square to the spiral, so neighbours don't overlap at the corners. A square looks the same after a
    /// quarter turn, so of the four ways to do that, this takes the one with the most upright text.
    func orientation(for element: Element) -> simd_quatf {
        guard element.number > 1 else { return Orientation.identity }   // H is the centre: nothing to line up with
        let outward = spot(for: element).outward
        let angle = atan2(-outward.x, outward.y)   // anticlockwise from upright
        let tilt = angle - (angle / (.pi / 2)).rounded() * (.pi / 2)
        return simd_quatf(angle: tilt, axis: [0, 0, 1])
    }

    // MARK: The line itself, for the guides

    /// The whole spiral from H to Og as one line.
    func path() -> [SIMD2<Float>] {
        var points: [SIMD2<Float>] = []
        for period in 1...7 {
            var from: Float = 0
            func arc(to end: Float) {
                let steps = max(1, Int((end - from) / 4))
                points += (0...steps).map { mainSpot(period: period, sweep: from + (end - from) * Float($0) / Float(steps)).point }
            }
            for peninsula in Peninsula.allCases where period >= peninsula.firstPeriod {
                // Leave the arc where the row's side meets it.
                let half = atan2(halfWidth(peninsula, period: period), base(peninsula, period: period)) * 180 / .pi
                arc(to: sweep(peninsula) - half)
                let total = length(peninsula, period: period)
                points += (0...60).map { spot(peninsula, period: period, distance: total * Float($0) / 60).point }
                from = sweep(peninsula) + half
            }
            arc(to: period == 7 ? sweep(mainColumn: 7) : 360)
        }
        return points
    }
}
