import Testing
@testable import PeriodicHelix

/// The detail view's text (spec §8): idealized vs. real configuration, facts and properties.
@Suite struct ElementDetailsTests {
    let store = try! ElementStore.bundled()

    func details(_ symbol: String, _ convention: Group3Convention = .luLr) -> ElementDetails {
        ElementDetails(element: store.element(symbol: symbol)!, convention: convention)
    }

    func value(_ rows: [ElementDetails.Row], _ label: String) -> String? {
        rows.first { $0.label == label }?.value
    }

    @Test func chromiumShowsBothConfigurations() {
        let cr = details("Cr")
        #expect(cr.isException)
        #expect(cr.realConfiguration == "1s² 2s² 2p⁶ 3s² 3p⁶ 4s¹ 3d⁵")
        #expect(cr.idealizedConfiguration == "1s² 2s² 2p⁶ 3s² 3p⁶ 4s² 3d⁴")
        #expect(!details("Fe").isException)
    }

    @Test func addedElectronMatchesTheQuantumNumberModel() {
        let fe = details("Fe").addedElectron   // spec test 6: Fe = (3, 2, k 5, m_ℓ +2, m_s −½)
        #expect(value(fe, "Subshell") == "3d")
        #expect(value(fe, "m_ℓ") == "+2")
        #expect(value(fe, "m_s") == "−½")
    }

    @Test func factsFollowTheGroup3Convention() {
        #expect(value(details("La").facts, "Group") == "None (f-block)")
        #expect(value(details("La", .laAc).facts, "Group") == "3")
        #expect(value(details("La", .laAc).facts, "Block") == "d")
        #expect(value(details("Fe").facts, "Atomic mass") == "55.845 u")
        #expect(value(details("Og").facts, "Atomic mass") == "[294]")
    }

    @Test func discoveryYears() {
        #expect(store.elements.allSatisfy { $0.discoveryYear != nil })
        #expect(value(details("K").facts, "Discovered") == "1702")
        #expect(value(details("K").facts, "Isolated") == "1807")
        #expect(value(details("Ni").facts, "Isolated") == nil)   // same year: shown once
        #expect(value(details("Au").facts, "Known since") == "About 40,000 BC")
        #expect(value(details("Fe").facts, "Known since") == "About 5000 BC")
        #expect(value(details("As").facts, "Known since") == "About AD 300")
        #expect(value(details("Og").facts, "Discovered") == "2002")
        for element in store.elements {
            if let isolated = element.isolationYear { #expect(isolated >= element.discoveryYear!) }
        }
    }

    @Test func tilesAreDescribedForVoiceOver() {
        #expect(details("Fe").spokenLabel == "Iron, F e, element 26")
        #expect(details("Fe").spokenValue == "Transition metal, period 4, group 8")
        #expect(details("Ce").spokenValue == "Lanthanide, period 6, f-block")
    }

    @Test @MainActor func opensInThe18ColumnTable() {
        #expect(TableModel().layoutKind == .flat)
    }

    @Test func missingPropertiesSayNoData() {
        let og = details("Og").properties
        #expect(value(og, "Electronegativity") == ElementDetails.noData)
        #expect(value(details("O").properties, "Electronegativity") == "3.44")
        #expect(value(details("Fe").properties, "Melting point")?.hasSuffix("°C)") == true)
    }

    @Test func formatting() {
        #expect(ElementDetails.decimal(2.50, places: 2) == "2.5")
        #expect(ElementDetails.decimal(-0.001, places: 1) == "0")
        #expect(ElementDetails.decimal(-38.83, places: 1) == "−38.8")
        #expect(ElementDetails.signed(0) == "0" && ElementDetails.signed(-3) == "−3")
        #expect(ElementDetails.superscripted("7p10") == "7p¹⁰")
    }

    @Test func tileEntityNamesGiveBackTheAtomicNumber() {
        #expect(ElementEntityFactory.atomicNumber(fromEntityName: "element-26") == 26)
        #expect(ElementEntityFactory.atomicNumber(fromEntityName: "highlight") == nil)
    }
}
