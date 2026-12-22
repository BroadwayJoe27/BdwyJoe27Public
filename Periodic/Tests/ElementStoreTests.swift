import Foundation
import Testing
@testable import PeriodicHelix

/// Spec §10 test 1, plus the load-time checks of §4.
@Suite struct ElementStoreTests {
    let store: ElementStore

    init() throws {
        store = try ElementStore.bundled()
    }

    @Test func loads118ElementsNumberedWithoutGaps() {
        #expect(store.elements.count == 118)
        #expect(store.elements.map(\.number) == Array(1...118))
    }

    @Test func symbolsAndNamesAreUnique() {
        #expect(Set(store.elements.map(\.symbol)).count == 118)
        #expect(Set(store.elements.map(\.name)).count == 118)
    }

    @Test func eachPeriodHasTheRightCount() {
        let counts = (1...7).map { p in store.elements.filter { $0.period == p }.count }
        #expect(counts == [2, 8, 8, 18, 18, 32, 32])
    }

    @Test func usesCurrentIUPACNames() {
        let expected: [Int: (String, String)] = [
            110: ("Ds", "Darmstadtium"), 113: ("Nh", "Nihonium"), 114: ("Fl", "Flerovium"),
            115: ("Mc", "Moscovium"), 116: ("Lv", "Livermorium"), 117: ("Ts", "Tennessine"), 118: ("Og", "Oganesson"),
        ]
        for (z, (symbol, name)) in expected {
            #expect(store.element(number: z)?.symbol == symbol)
            #expect(store.element(number: z)?.name == name)
        }
        #expect(!store.elements.contains { $0.symbol.hasPrefix("Uu") || $0.name.hasPrefix("Unun") })
    }

    @Test func lookupsWork() {
        #expect(store.element(number: 26)?.symbol == "Fe")
        #expect(store.element(symbol: "Au")?.number == 79)
        #expect(store.element(number: 0) == nil)
        #expect(store.element(number: 119) == nil)
    }

    @Test func fBlockElementsHaveNoGroup() {
        for element in store.elements {
            #expect((element.block == .f) == (element.group == nil), "\(element.symbol)")
        }
    }

    @Test func optionalPropertiesArePlausible() {
        for e in store.elements {
            #expect(e.atomicMass.value! > 0)
            if let en = e.electronegativity.value { #expect((0.5...4.0).contains(en), "\(e.symbol) EN \(en)") }
            #expect((25...270).contains(e.covalentRadius.value!), "\(e.symbol) covalent radius")
            if let r = e.vanDerWaalsRadius.value { #expect((100...350).contains(r), "\(e.symbol) radius \(r)") }
            #expect((3.5...25).contains(e.ionizationEnergy.value!), "\(e.symbol) ionization energy")
            if let ea = e.electronAffinity.value { #expect((0...3.7).contains(ea), "\(e.symbol) affinity \(ea)") }
            #expect((0.00005...30).contains(e.density.value!), "\(e.symbol) density")
            if let mp = e.meltingPoint.value, let bp = e.boilingPoint.value, e.symbol != "As" {   // arsenic sublimes
                #expect(mp < bp, "\(e.symbol) melts at \(mp), boils at \(bp)")
            }
        }
        #expect(store.element(symbol: "F")?.electronegativity.value == 3.98)
    }

    @Test func phaseAgreesWithTheMeltingAndBoilingPoints() {
        for e in store.elements {
            guard let mp = e.meltingPoint.value, let bp = e.boilingPoint.value, e.symbol != "As" else { continue }
            let expected: Phase = 298.15 < mp ? .solid : 298.15 < bp ? .liquid : .gas
            #expect(e.phase.value == expected, "\(e.symbol)")
        }
    }

    @Test func everyValueHasASourceAndEveryGapAReason() {
        func check<V>(_ e: Element, _ name: String, _ s: Sourced<V>) {
            if s.value != nil {
                #expect([.measured, .estimated, .predicted].contains(s.kind), "\(e.symbol) \(name)")
                #expect(s.source.flatMap { DataSource.all[$0] } != nil, "\(e.symbol) \(name) source \(s.source ?? "none")")
            } else {
                #expect([.notMeasured, .noValue, .notApplicable].contains(s.kind), "\(e.symbol) \(name)")
                #expect(s.kind != .notApplicable || s.note != nil, "\(e.symbol) \(name) needs a note")
            }
            // Nobody has seen fermium or anything beyond it in bulk.
            if e.number >= 100, ["melting", "boiling", "density", "phase"].contains(name) {
                #expect(s.kind == .predicted || s.kind == .notMeasured, "\(e.symbol) \(name) can't be measured")
            }
        }
        for e in store.elements {
            check(e, "mass", e.atomicMass); check(e, "phase", e.phase); check(e, "EN", e.electronegativity)
            check(e, "covalent", e.covalentRadius); check(e, "vdW", e.vanDerWaalsRadius)
            check(e, "ionization", e.ionizationEnergy); check(e, "affinity", e.electronAffinity)
            check(e, "oxidation", e.oxidationStates); check(e, "melting", e.meltingPoint)
            check(e, "boiling", e.boilingPoint); check(e, "density", e.density)
            #expect(e.stableIsotopes.isEmpty == (e.longestLivedIsotope != nil), "\(e.symbol) isotopes")
            #expect(e.stableIsotopes.isEmpty || e.occurrence == .primordial, "\(e.symbol) occurrence")
        }
        #expect(store.elements.filter { !$0.stableIsotopes.isEmpty }.count == 80)
        #expect(store.elements.filter { $0.occurrence == .primordial }.count == 83)   // plus Bi, Th and U
    }

    // MARK: - Validation rejects bad data (the "fail loudly" path)

    private func problems(after change: (inout [Element]) -> Void) -> [String] {
        var elements = store.elements
        change(&elements)
        return ElementStore.problems(in: elements.sorted { $0.number < $1.number })
    }

    @Test func goodDataHasNoProblems() {
        #expect(ElementStore.problems(in: store.elements).isEmpty)
    }

    @Test func missingElementIsReported() {
        let problems = problems { $0.removeAll { $0.number == 50 } }
        #expect(problems.contains { $0.contains("expected 118") })
        #expect(problems.contains { $0.contains("missing [50]") })
    }

    @Test func duplicateSymbolIsReported() {
        let problems = problems { elements in
            elements[49].symbol = "Sb"
        }
        #expect(problems.contains { $0.contains("repeated symbols: Sb") })
    }

    @Test func wrongPeriodCountIsReported() {
        let problems = problems { elements in
            elements[18].period = 3   // potassium
        }
        #expect(problems.contains { $0.contains("elements per period") })
    }

    @Test func invalidDataThrows() throws {
        let truncated = try JSONEncoder().encode(Array(store.elements.prefix(117)))
        #expect(throws: ElementStore.LoadError.self) { try ElementStore(data: truncated) }
    }
}
