// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// The standard 18-column table with the f-block as two rows underneath (spec §6.2).
/// Centred on the origin, period 1 on top.
struct FlatTableLayout: TableLayout {
    var convention: Group3Convention = .luLr

    let id = "flat"
    let displayName = "18-column table"

    /// The f-block rows start this many rows below period 1 (a 0.6-row gap under period 7).
    static let fBlockFirstRow: Float = 7.6

    func position(for element: Element) -> SIMD3<Float> {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        let column: Float, row: Float
        if let group = ColumnMapping.group(forColumn: cell.column) {
            column = Float(group - 1)
            row = Float(cell.period - 1)
        } else {
            // f-block columns 2–15 sit under groups 3–16.
            column = Float(cell.column)
            row = Self.fBlockFirstRow + Float(cell.period - 6)
        }
        return [(column - 8.5) * TableSpacing.slot, (4.3 - row) * TableSpacing.pitch, 0]
    }

    func orientation(for element: Element) -> simd_quatf { Orientation.identity }
}
