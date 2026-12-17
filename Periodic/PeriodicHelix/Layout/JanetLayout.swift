// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Janet's left-step table (spec §6.4): one row per value of n + ℓ, with the blocks running f, d, p, s from
/// left to right. Rows end with the s-block, so He sits above Be, and reading it gives the filling order.
/// It places each element by its added electron, so the Group 3 convention doesn't apply.
struct JanetLayout: TableLayout {
    let id = "janet"
    let displayName = "Janet left-step table"

    static let rowCount = 8
    /// First column of each block, indexed by ℓ (s, p, d, f).
    static let firstColumn = [30, 24, 14, 0]

    /// Row n + ℓ (1–8) and column 0–31.
    static func cell(forAtomicNumber z: Int) -> (row: Int, column: Int) {
        let electron = Aufbau.addedElectron(atomicNumber: z)
        return (electron.n + electron.l, firstColumn[electron.l] + electron.k)
    }

    static func position(row: Int, column: Float) -> SIMD3<Float> {
        [(column - 15.5) * TableSpacing.slot, (4.5 - Float(row)) * TableSpacing.pitch, 0]
    }

    func position(for element: Element) -> SIMD3<Float> {
        let cell = Self.cell(forAtomicNumber: element.number)
        return Self.position(row: cell.row, column: Float(cell.column))
    }

    func orientation(for element: Element) -> simd_quatf { Orientation.identity }
}
