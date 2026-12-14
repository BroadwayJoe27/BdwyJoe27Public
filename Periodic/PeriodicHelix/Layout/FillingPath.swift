// Pure logic: no SwiftUI or RealityKit imports (spec §3).

/// Playback of the filling path (spec §6.8): which element is current, and stepping through
/// Z = 1…118 at about 0.25 s per element, at 0.5×, 1× or 2×.
struct FillingPlayback: Sendable, Equatable {
    static let secondsPerElement = 0.25
    static let speeds: [Double] = [0.5, 1, 2]
    static let range = 1...Aufbau.maxAtomicNumber

    /// The current element's atomic number.
    private(set) var z = 1
    private(set) var isPlaying = false
    var speed: Double = 1
    private var elapsed = 0.0

    /// Starts playing; from the start again if it had reached the end.
    mutating func play() {
        if z >= Self.range.upperBound { z = Self.range.lowerBound }
        isPlaying = true
        elapsed = 0
    }

    mutating func pause() {
        isPlaying = false
    }

    mutating func togglePlaying() {
        isPlaying ? pause() : play()
    }

    /// Jumps to an element (the scrubber). Pauses playback.
    mutating func scrub(to number: Int) {
        pause()
        z = min(max(number, Self.range.lowerBound), Self.range.upperBound)
    }

    /// Steps forward or back (← and →). Pauses playback.
    mutating func step(by count: Int) {
        scrub(to: z + count)
    }

    /// Moves time on by `deltaTime` seconds. Returns true if the current element changed.
    /// Stops at Og.
    @discardableResult
    mutating func advance(by deltaTime: Double) -> Bool {
        guard isPlaying else { return false }
        elapsed += deltaTime * speed
        var changed = false
        while elapsed >= Self.secondsPerElement, isPlaying {
            elapsed -= Self.secondsPerElement
            if z < Self.range.upperBound {
                z += 1
                changed = true
            }
            if z == Self.range.upperBound { isPlaying = false }
        }
        return changed
    }
}

/// The caption under the filling path: the subshell being filled and the idealized configuration.
enum FillingCaption {
    /// "4s → 3d" when this element starts a new subshell, otherwise "filling 3d".
    static func step(atomicNumber z: Int) -> String {
        let current = Aufbau.addedElectron(atomicNumber: z).subshell
        guard z > 1 else { return "filling \(current)" }
        let previous = Aufbau.addedElectron(atomicNumber: z - 1).subshell
        return previous == current ? "filling \(current)" : "\(previous) → \(current)"
    }

    /// True when this element starts a new subshell.
    static func startsSubshell(atomicNumber z: Int) -> Bool {
        Aufbau.addedElectron(atomicNumber: z).k == 0
    }
}
