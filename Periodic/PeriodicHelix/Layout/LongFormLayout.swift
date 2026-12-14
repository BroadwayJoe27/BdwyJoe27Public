// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Spacing shared by the flat tables and the helix (spec §6.1): a slot is 1.1 tile widths,
/// a row 1.3 tile heights.
enum TableSpacing {
    static let slot: Float = 1.1 * TileMetrics.width
    static let pitch: Float = 1.3 * TileMetrics.height
}

/// The flat 32-column long form (spec §6.3): the helix unrolled. Centred on the origin, period 1 on top.
struct LongFormLayout: TableLayout {
    var convention: Group3Convention = .luLr

    let id = "long"
    let displayName = "32-column table"

    func position(for element: Element) -> SIMD3<Float> {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        return [(Float(cell.column) - 15.5) * TableSpacing.slot, (4 - Float(cell.period)) * TableSpacing.pitch, 0]
    }

    func orientation(for element: Element) -> simd_quatf { Orientation.identity }
}
