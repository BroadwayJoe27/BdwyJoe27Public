// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import Foundation
import simd

/// A tile's place and facing.
struct Pose: Equatable, Sendable {
    var position: SIMD3<Float>
    var orientation: simd_quatf
}

/// Moves a set of poses to new ones over time with ease-in-out, each one starting a little after
/// the one before it for a "wave" (spec §6.10). Pure: the scene asks it for poses each frame.
struct Morph: Sendable {
    let from: [Pose]
    let to: [Pose]
    /// Seconds each pose takes to move.
    let duration: Double
    /// Extra delay per index, in seconds.
    let stagger: Double

    static let defaultDuration = 0.8
    static let defaultStagger = 0.003

    init(from: [Pose], to: [Pose], duration: Double = Morph.defaultDuration, stagger: Double = Morph.defaultStagger) {
        precondition(from.count == to.count, "a morph needs one target per pose")
        self.from = from
        self.to = to
        self.duration = duration
        self.stagger = stagger
    }

    /// Seconds until the last pose arrives.
    var totalDuration: Double { duration + stagger * Double(max(0, from.count - 1)) }

    func isFinished(at time: Double) -> Bool { time >= totalDuration }

    /// Cubic ease-in-out: 0 → 0, 1 → 1, slow at both ends.
    static func ease(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }

    /// How far pose `index` has travelled at `time`, from 0 to 1, eased.
    func progress(of index: Int, at time: Double) -> Double {
        Self.ease((time - stagger * Double(index)) / duration)
    }

    func pose(at index: Int, time: Double) -> Pose {
        let k = progress(of: index, at: time)
        let a = from[index], b = to[index]
        if k <= 0 { return a }   // exact endpoints, so tiles rest exactly on their layout
        if k >= 1 { return b }
        return Pose(position: simd_mix(a.position, b.position, SIMD3(repeating: Float(k))),
                    orientation: Self.slerp(a.orientation, b.orientation, Float(k)))
    }

    /// Spherical interpolation along the shorter arc.
    static func slerp(_ a: simd_quatf, _ b: simd_quatf, _ t: Float) -> simd_quatf {
        let b = simd_dot(a.vector, b.vector) < 0 ? simd_quatf(vector: -b.vector) : b
        return simd_slerp(a, b, t)
    }
}

extension TableLayout {
    func pose(for element: Element) -> Pose {
        Pose(position: position(for: element), orientation: orientation(for: element))
    }
}
