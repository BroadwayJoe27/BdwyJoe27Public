// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).
import simd

/// Places each element by the quantum numbers of its added electron (spec §6.6).
/// Shell n is a sphere of radius n·Δr; each subshell is a ring at its own latitude; each group is a ray.
/// Ignores `Group3Convention`: Madelung order already matches Lu/Lr.
struct QuantumNumberLayout: TableLayout {
    struct Parameters: Sendable, Equatable {
        /// Δr, the gap between shells, in tile widths.
        var shellSpacing: Float = 1.5
        /// Ring latitude per ℓ (s, p, d, f), in degrees.
        var latitudeDegrees: [Float] = [50, 15, -15, -45]
        /// Angle added to every tile of a ring per ℓ (s, p, d, f), in degrees, so rings don't line up.
        var offsetDegrees: [Float] = [0, 10, 18, 12]
    }

    var parameters = Parameters()

    let id = "quantum"
    let displayName = "Quantum numbers"

    /// The unit direction u(ℓ, k) shared by every element whose added electron has this ℓ and k.
    func direction(for electron: AddedElectron) -> SIMD3<Float> {
        let degrees = Float.pi / 180
        let theta = 2 * .pi * (Float(electron.k) + 0.5) / Float(electron.subshell.capacity)
            + parameters.offsetDegrees[electron.l] * degrees
        let phi = parameters.latitudeDegrees[electron.l] * degrees
        return [cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta)]
    }

    func radius(forShell n: Int) -> Float { Float(n) * parameters.shellSpacing }

    func position(for element: Element) -> SIMD3<Float> {
        let electron = Aufbau.addedElectron(atomicNumber: element.number)
        return direction(for: electron) * radius(forShell: electron.n)
    }

    func orientation(for element: Element) -> simd_quatf {
        Orientation.facing(direction(for: Aufbau.addedElectron(atomicNumber: element.number)))
    }
}
