// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Places points evenly by arc length along a curve (spec §6.7).
enum ArcSampler {
    struct Sample: Sendable {
        /// Curve parameter, 0...1.
        let t: Double
        /// Distance along the curve from t = 0.
        let arcLength: Double
        let point: SIMD3<Double>
    }

    /// `count` points at arc lengths L·(i + 1)/(count + 1), leaving one spacing free at each end.
    /// The curve is measured with `resolution` straight segments.
    static func sample(count: Int, resolution: Int = 400, curve: (Double) -> SIMD3<Double>) -> [Sample] {
        precondition(count > 0 && resolution > 1)
        var lengths = [0.0]
        lengths.reserveCapacity(resolution + 1)
        var previous = curve(0)
        for i in 1...resolution {
            let point = curve(Double(i) / Double(resolution))
            lengths.append(lengths[i - 1] + simd_distance(point, previous))
            previous = point
        }
        let total = lengths[resolution]

        var samples: [Sample] = []
        var j = 1
        for i in 0..<count {
            let target = total * Double(i + 1) / Double(count + 1)
            while j < resolution && lengths[j] < target { j += 1 }
            let segment = lengths[j] - lengths[j - 1]
            let fraction = segment > 0 ? (target - lengths[j - 1]) / segment : 0
            let t = (Double(j - 1) + fraction) / Double(resolution)
            samples.append(Sample(t: t, arcLength: target, point: curve(t)))
        }
        return samples
    }

    /// Length of a curve between two parameters, measured with `resolution` segments.
    static func length(from t0: Double, to t1: Double, resolution: Int = 2000, curve: (Double) -> SIMD3<Double>) -> Double {
        var total = 0.0
        var previous = curve(t0)
        for i in 1...resolution {
            let point = curve(t0 + (t1 - t0) * Double(i) / Double(resolution))
            total += simd_distance(point, previous)
            previous = point
        }
        return total
    }
}
