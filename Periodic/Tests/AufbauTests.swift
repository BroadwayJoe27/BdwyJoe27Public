import Testing
@testable import PeriodicHelix

/// Spec §10 tests 6 and 8.
@Suite struct AufbauTests {
    let store = try! ElementStore.bundled()

    @Test func fillingOrderMatchesTheSpec() {
        let spec = "1s 2s 2p 3s 3p 4s 3d 4p 5s 4d 5p 6s 4f 5d 6p 7s 5f 6d 7p"
        #expect(Aufbau.order.map(\.description).joined(separator: " ") == spec)
    }

    @Test func subshellCountsAddUpTo118() {
        #expect(Aufbau.order.map(\.capacity).reduce(0, +) == 118)
        #expect(Aufbau.addedElectrons.count == 118)
    }

    @Test func spotChecks() {
        func check(_ z: Int, n: Int, l: Int, k: Int) {
            let e = Aufbau.addedElectron(atomicNumber: z)
            #expect(e.n == n && e.l == l && e.k == k, "Z=\(z) got \(e.subshell) k \(e.k)")
        }
        check(1, n: 1, l: 0, k: 0)      // H
        check(26, n: 3, l: 2, k: 5)     // Fe
        check(57, n: 4, l: 3, k: 0)     // La
        check(71, n: 5, l: 2, k: 0)     // Lu
        check(118, n: 7, l: 1, k: 5)    // Og
        let iron = Aufbau.addedElectron(atomicNumber: 26)
        #expect(iron.ml == 2)
        #expect(iron.ms == -0.5)
    }

    @Test func hundsRuleFillsEachOrbitalOnceFirst() {
        // 3d: Sc–Mn spin up with mℓ +2…−2, then Fe–Zn spin down with mℓ +2…−2.
        let electrons = (21...30).map { Aufbau.addedElectron(atomicNumber: $0) }
        #expect(electrons.map(\.ml) == [2, 1, 0, -1, -2, 2, 1, 0, -1, -2])
        #expect(electrons.map(\.ms) == Array(repeating: 0.5, count: 5) + Array(repeating: -0.5, count: 5))
    }

    @Test func noTwoElementsShareQuantumNumbers() {
        let keys = Aufbau.addedElectrons.map { [$0.n, $0.l, $0.k] }
        #expect(Set(keys).count == 118)
        let quantumNumbers = Aufbau.addedElectrons.map { "\($0.n) \($0.l) \($0.ml) \($0.ms)" }
        #expect(Set(quantumNumbers).count == 118)
    }

    @Test func idealizedConfigurations() {
        #expect(Aufbau.idealizedConfigurationString(atomicNumber: 26) == "1s2 2s2 2p6 3s2 3p6 4s2 3d6")
        #expect(Aufbau.idealizedConfigurationString(atomicNumber: 24).hasSuffix("4s2 3d4"))
        #expect(Aufbau.idealizedConfigurationString(atomicNumber: 57).hasSuffix("6s2 4f1"))
    }

    @Test func knownExceptionsAreFlagged() {
        let spec: Set = ["Cr", "Cu", "Nb", "Mo", "Ru", "Rh", "Pd", "Ag", "Pt", "Au", "La", "Ce", "Gd", "Ac", "Th", "Pa", "U", "Np", "Cm"]
        let flagged = Set(store.elements.filter(Aufbau.isException).map(\.symbol))
        #expect(spec.isSubset(of: flagged), "not flagged: \(spec.subtracting(flagged).sorted())")
        #expect(!flagged.contains("Fe") && !flagged.contains("Og"))
        #expect((19...30).contains(flagged.count), "flagged \(flagged.count): \(flagged.sorted())")
    }

    @Test func everyDataConfigurationParses() {
        for e in store.elements {
            let counts = Aufbau.parse(configuration: e.electronConfiguration)
            #expect(counts?.values.reduce(0, +) == e.number, "\(e.symbol): \(e.electronConfiguration)")
        }
    }
}
