// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Each period is one full turn; each group a vertical line (spec §6.1).
struct HelixLayout: TableLayout {
    var convention: Group3Convention = .luLr

    let id = "helix"
    let displayName = "Helix"

    /// Chosen so one slot, 2πR/32, is 1.1 tile widths.
    static let radius = Float(ColumnMapping.columnCount) * TableSpacing.slot / (2 * .pi)
    static let pitch = TableSpacing.pitch
    /// Shifts the helix down so its middle sits at y = 0, like the other layouts.
    static let verticalOffset = 3.5 * pitch

    func angle(for element: Element) -> Float {
        2 * .pi * Float(ColumnMapping.cell(for: element, convention: convention).column) / Float(ColumnMapping.columnCount)
    }

    func position(for element: Element) -> SIMD3<Float> {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        let theta = angle(for: element)
        let y = (Float(cell.period - 1) + Float(cell.column) / Float(ColumnMapping.columnCount)) * Self.pitch - Self.verticalOffset
        return Orientation.radial(theta) * Self.radius + SIMD3(0, y, 0)
    }

    func orientation(for element: Element) -> simd_quatf {
        Orientation.yaw(angle(for: element))
    }
}
