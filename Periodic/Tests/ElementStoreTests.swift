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
            #expect(e.atomicMass > 0)
            if let en = e.electronegativityPauling { #expect((0.5...4.0).contains(en), "\(e.symbol) EN \(en)") }
            if let r = e.atomicRadiusPm { #expect((20...400).contains(r), "\(e.symbol) radius \(r)") }
            if let mp = e.meltingPointK { #expect(mp > 0, "\(e.symbol) melting point \(mp)") }
            if let d = e.densityGcm3 { #expect(d > 0, "\(e.symbol) density \(d)") }
        }
        #expect(store.element(symbol: "F")?.electronegativityPauling == 3.98)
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
            let tin = elements[49]
            elements[49] = Element(number: tin.number, symbol: "Sb", name: tin.name, atomicMass: tin.atomicMass,
                                   period: tin.period, group: tin.group, block: tin.block, category: tin.category,
                                   electronegativityPauling: nil, atomicRadiusPm: nil, meltingPointK: nil,
                                   densityGcm3: nil, electronConfiguration: tin.electronConfiguration, discoveryYear: nil)
        }
        #expect(problems.contains { $0.contains("repeated symbols: Sb") })
    }

    @Test func wrongPeriodCountIsReported() {
        let problems = problems { elements in
            let k = elements[18]   // potassium, moved into period 3
            elements[18] = Element(number: k.number, symbol: k.symbol, name: k.name, atomicMass: k.atomicMass,
                                   period: 3, group: k.group, block: k.block, category: k.category,
                                   electronegativityPauling: nil, atomicRadiusPm: nil, meltingPointK: nil,
                                   densityGcm3: nil, electronConfiguration: k.electronConfiguration, discoveryYear: nil)
        }
        #expect(problems.contains { $0.contains("elements per period") })
    }

    @Test func invalidDataThrows() throws {
        let truncated = try JSONEncoder().encode(Array(store.elements.prefix(117)))
        #expect(throws: ElementStore.LoadError.self) { try ElementStore(data: truncated) }
    }
}
