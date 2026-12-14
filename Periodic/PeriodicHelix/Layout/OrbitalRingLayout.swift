// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import Foundation
import simd

/// Rings by period, with the d-block arching up and the f-block arching down out of the plane (spec §6.7).
struct OrbitalRingLayout: TableLayout {
    struct Parameters: Sendable, Equatable {
        /// Δρ, the gap between period rings, in tile widths.
        var ringSpacing: Float = 1.6
        /// H_d, height of the d-block arch, in tile widths.
        var dHeight: Float = 6
        /// H_f, depth of the f-block arch, in tile widths.
        var fHeight: Float = 8
        /// Share of the gap between groups 2 and 13 that each arch spans.
        var archWidth: Float = 1
        /// Profile exponent a in y = ±H·sin(πt)^a; below 1 flattens the top.
        var archExponent: Float = 0.5
    }

    enum Ribbon: Sendable { case d, f }

    let parameters: Parameters
    let convention: Group3Convention
    private let samples: [RibbonKey: [ArcSampler.Sample]]

    let id = "rings"
    let displayName = "Orbital rings"

    /// Angles of the eight main-group rays: index j is s columns 0–1, then p columns 26–31.
    static let mainGroupCount = 8
    static func mainGroupAngle(_ j: Int) -> Float { 2 * .pi * Float(j) / Float(mainGroupCount) }

    private struct RibbonKey: Hashable { let period: Int; let ribbon: Ribbon }

    init(parameters: Parameters = Parameters(), convention: Group3Convention = .luLr) {
        self.parameters = parameters
        self.convention = convention
        var samples: [RibbonKey: [ArcSampler.Sample]] = [:]
        for period in 4...7 {
            samples[RibbonKey(period: period, ribbon: .d)] = ArcSampler.sample(count: 10, curve: Self.curve(period, .d, parameters))
        }
        for period in 6...7 {
            samples[RibbonKey(period: period, ribbon: .f)] = ArcSampler.sample(count: 14, curve: Self.curve(period, .f, parameters))
        }
        self.samples = samples
    }

    func ringRadius(period: Int) -> Float { Float(period) * parameters.ringSpacing }

    /// The arch a ribbon follows, for t from 0 to 1.
    func curve(period: Int, ribbon: Ribbon) -> (Double) -> SIMD3<Double> {
        Self.curve(period, ribbon, parameters)
    }

    /// The arc-length samples a ribbon's tiles sit on, in column order.
    func ribbonSamples(period: Int, ribbon: Ribbon) -> [ArcSampler.Sample] {
        samples[RibbonKey(period: period, ribbon: ribbon)] ?? []
    }

    private static func curve(_ period: Int, _ ribbon: Ribbon, _ p: Parameters) -> (Double) -> SIMD3<Double> {
        let rho = Double(period) * Double(p.ringSpacing)
        let theta1 = Double(mainGroupAngle(1)), theta2 = Double(mainGroupAngle(2))
        let width = (theta2 - theta1) * Double(p.archWidth)
        // The f arch starts at group 2 and dips; the d arch ends at group 13 and rises.
        let start = ribbon == .f ? theta1 : theta2 - width
        let height = ribbon == .f ? -Double(p.fHeight) : Double(p.dHeight)
        let exponent = Double(p.archExponent)
        return { t in
            let theta = start + width * t
            return [rho * Foundation.sin(theta), height * Foundation.pow(Foundation.sin(Double.pi * t), exponent), rho * Foundation.cos(theta)]
        }
    }

    private func ribbonPlacement(for element: Element) -> (sample: ArcSampler.Sample, theta: Float)? {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        let ribbon: Ribbon, index: Int
        switch ColumnMapping.block(forColumn: cell.column) {
        case .d where element.number != 2: (ribbon, index) = (.d, cell.column - 16)
        case .f: (ribbon, index) = (.f, cell.column - 2)
        default: return nil
        }
        let sample = ribbonSamples(period: cell.period, ribbon: ribbon)[index]
        return (sample, Float(atan2(sample.point.x, sample.point.z)))
    }

    private func mainGroupAngle(for element: Element) -> Float {
        let column = ColumnMapping.cell(for: element, convention: convention).column
        return Self.mainGroupAngle(column < 2 ? column : column - 24)
    }

    func position(for element: Element) -> SIMD3<Float> {
        if let placement = ribbonPlacement(for: element) {
            return SIMD3<Float>(placement.sample.point)
        }
        return Orientation.radial(mainGroupAngle(for: element)) * ringRadius(period: element.period)
    }

    func orientation(for element: Element) -> simd_quatf {
        if let placement = ribbonPlacement(for: element) {
            return Orientation.yaw(placement.theta)
        }
        return Orientation.flatFacingUp(atAngle: mainGroupAngle(for: element))
    }
}
