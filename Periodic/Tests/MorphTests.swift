import simd
import Testing
@testable import PeriodicHelix

/// Layout transitions (spec §6.10): ease-in-out over about 0.8 s, with a small stagger by atomic number.
@Suite struct MorphTests {
    let elements = try! ElementStore.bundled().elements

    @Test func easingStartsAndEndsGently() {
        #expect(Morph.ease(0) == 0)
        #expect(Morph.ease(1) == 1)
        #expect(abs(Morph.ease(0.5) - 0.5) < 1e-12)
        #expect(Morph.ease(-1) == 0 && Morph.ease(2) == 1)
        #expect(Morph.ease(0.1) < 0.1 && Morph.ease(0.9) > 0.9)   // slow at both ends
        var previous = 0.0
        for i in 1...100 {
            let value = Morph.ease(Double(i) / 100)
            #expect(value >= previous)
            previous = value
        }
    }

    @Test func morphRunsFromOneLayoutToAnother() {
        let a = QuantumNumberLayout(), b = HelixLayout()
        let morph = Morph(from: elements.map(a.pose(for:)), to: elements.map(b.pose(for:)))
        #expect(abs(morph.totalDuration - (0.8 + 0.003 * 117)) < 1e-9)
        for i in elements.indices {
            #expect(morph.pose(at: i, time: 0) == a.pose(for: elements[i]))
            let end = morph.pose(at: i, time: morph.totalDuration)
            #expect(simd_distance(end.position, b.position(for: elements[i])) < 1e-5)
            #expect(abs(abs(simd_dot(end.orientation.vector, b.orientation(for: elements[i]).vector)) - 1) < 1e-5)
        }
        #expect(!morph.isFinished(at: 0.8))
        #expect(morph.isFinished(at: morph.totalDuration))
    }

    @Test func staggerDelaysLaterElements() {
        let a = LongFormLayout(), b = FlatTableLayout()
        let morph = Morph(from: elements.map(a.pose(for:)), to: elements.map(b.pose(for:)))
        let time = 0.2
        #expect(morph.progress(of: 0, at: time) > 0)
        #expect(morph.progress(of: 117, at: time) == 0)   // Og starts 0.351 s in
        #expect(morph.progress(of: 0, at: time) > morph.progress(of: 50, at: time))
    }

    @Test func slerpTakesTheShortWay() {
        let a = simd_quatf(angle: 0.1, axis: [0, 1, 0])
        let b = simd_quatf(vector: -simd_quatf(angle: 0.3, axis: [0, 1, 0]).vector)   // same rotation, other sign
        let mid = Morph.slerp(a, b, 0.5)
        #expect(abs(mid.angle - 0.2) < 1e-5)
    }

    @Test func everyLayoutKindBuildsAndHasAShortcut() {
        #expect(LayoutKind.allCases.map(\.shortcutDigit) == ["1", "2", "3", "4", "5", "6", "7"])
        #expect(Set(LayoutKind.allCases.map { $0.makeLayout(convention: .luLr).id }).count == LayoutKind.allCases.count)
        #expect(LayoutKind.quantum.makeLayout(convention: .laAc).id == "quantum")
    }
}
