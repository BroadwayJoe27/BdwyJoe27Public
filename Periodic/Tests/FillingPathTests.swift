import simd
import Testing
@testable import PeriodicHelix

/// Filling-path animation and guides (spec §6.8–6.9).
@Suite struct FillingPathTests {
    let elements = try! ElementStore.bundled().elements

    @Test func playbackStepsAboutFourElementsASecond() {
        var playback = FillingPlayback()
        playback.play()
        #expect(playback.advance(by: 0.24) == false)
        #expect(playback.advance(by: 0.02) == true)
        #expect(playback.z == 2)
        playback.speed = 2
        playback.advance(by: 0.5)   // four more elements at 2×
        #expect(playback.z == 6)
    }

    @Test func playbackStopsAtOganessonAndRestarts() {
        var playback = FillingPlayback()
        playback.scrub(to: 117)
        playback.play()
        playback.advance(by: 10)
        #expect(playback.z == 118 && !playback.isPlaying)
        playback.play()
        #expect(playback.z == 1 && playback.isPlaying)
    }

    @Test func scrubbingAndSteppingPauseAndClamp() {
        var playback = FillingPlayback()
        playback.play()
        playback.step(by: -5)
        #expect(playback.z == 1 && !playback.isPlaying)
        playback.scrub(to: 500)
        #expect(playback.z == 118)
    }

    @Test func captionsNameTheSubshellChange() {
        #expect(FillingCaption.step(atomicNumber: 1) == "filling 1s")
        #expect(FillingCaption.step(atomicNumber: 21) == "4s → 3d")   // Sc
        #expect(FillingCaption.step(atomicNumber: 26) == "filling 3d")
        #expect(FillingCaption.step(atomicNumber: 57) == "6s → 4f")   // La
        #expect(FillingCaption.step(atomicNumber: 71) == "4f → 5d")   // Lu
    }

    /// §6.8: in the quantum-number model the path drops back toward the centre when 3d starts after 4s,
    /// and again for 4f and 5d.
    @Test func quantumPathDropsInwardAtTheLateSubshells() {
        let layout = QuantumNumberLayout()
        func r(_ z: Int) -> Float { simd_length(layout.position(for: elements[z - 1])) }
        #expect(r(21) < r(20))   // Ca 4s → Sc 3d
        #expect(r(57) < r(56))   // Ba 6s → La 4f
        #expect(r(89) < r(88))   // Ra 7s → Ac 5f
    }

    @Test func quantumGuidesHaveSevenShellsAndEveryRing() {
        let set = GuideGeometry.quantumGuides(QuantumNumberLayout())
        #expect(set.sphereRadii.count == 7)
        #expect(set.labels.filter { $0.text == "3d" }.count == 1)
        #expect(set.labels.filter { $0.text == "4f" }.count == 1)
        #expect(set.lines.count == Aufbau.order.count + 2 + 6 + 10 + 14)
        // Group labels 1, 2 and 3–18, each once.
        let groups = set.labels.compactMap { Int($0.text) }.sorted()
        #expect(groups == Array(1...18))
    }

    @Test func groupRaysRunThroughTheirMembers() {
        let layout = QuantumNumberLayout()
        let set = GuideGeometry.quantumGuides(layout)
        let label1 = set.labels.first { $0.text == "1" }!.position
        for symbol in ["Li", "Na", "K", "Rb", "Cs", "Fr"] {
            let p = layout.position(for: elements.first { $0.symbol == symbol }!)
            #expect(simd_length(simd_cross(simd_normalize(p), simd_normalize(label1))) < 1e-4)
        }
    }

    @Test func flatTablesHaveNoGuides() {
        #expect(GuideGeometry.guides(for: FlatTableLayout()) == nil)
        #expect(GuideGeometry.guides(for: LongFormLayout()) == nil)
        #expect(GuideGeometry.guides(for: OrbitalRingLayout())!.labels.count == 8)
        #expect(GuideGeometry.guides(for: HelixLayout())!.lines.count == 32)
    }

    @Test func tubeFacesPointOutward() {
        let tube = TubeMesh(polylines: [[[0, 0, 0], [0, 0, 2]]], radius: 0.1)
        #expect(tube.positions.count == 16 && tube.indices.count == 24)
        for t in stride(from: 0, to: tube.indices.count, by: 3) {
            let a = tube.positions[Int(tube.indices[t])], b = tube.positions[Int(tube.indices[t + 1])], c = tube.positions[Int(tube.indices[t + 2])]
            let faceNormal = simd_cross(b - a, c - a)
            let centre = (a + b + c) / 3
            #expect(simd_dot(faceNormal, SIMD3(centre.x, centre.y, 0)) > 0)
        }
    }
}
