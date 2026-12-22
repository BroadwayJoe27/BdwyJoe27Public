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
        #expect(details("Fe").addedSubshell == "3d" && value(fe, "n") == "3")
        #expect(value(fe, "m_ℓ") == "+2")
        #expect(value(fe, "m_s") == "−½")
    }

    @Test func placeFollowsTheGroup3Convention() {
        #expect(value(details("La").place, "Group") == "None")
        #expect(value(details("La", .laAc).place, "Group") == "3")
        #expect(value(details("La", .laAc).place, "Block") == "d")
        #expect(value(details("He").place, "Block") == "s")   // over the noble gases, but still s-block
        #expect(details("Fe").massText == "55.845 g/mol")
        #expect(details("Og").massText == "[294]")
    }

    @Test func nobleGasShorthand() {
        #expect(details("H").shortConfiguration == "1s¹" && details("He").shortConfiguration == "1s²")
        #expect(details("Ne").shortConfiguration == "[He] 2s² 2p⁶")
        #expect(details("Fe").shortConfiguration == "[Ar] 4s² 3d⁶")
        #expect(details("Pd").shortConfiguration == "[Kr] 4d¹⁰")
        #expect(details("Og").shortConfiguration == "[Rn] 7s² 5f¹⁴ 6d¹⁰ 7p⁶")
        #expect(details("Hs").configurationKind == .predicted && details("Lr").configurationKind == .measured)
    }

    @Test func valenceElectronCounts() {
        let expected = ["H": 1, "He": 2, "C": 4, "Ne": 8, "Sc": 3, "Cr": 6, "Fe": 8, "Cu": 11, "Zn": 12, "Ga": 3, "Br": 7,
                        "Pd": 10, "Xe": 8, "La": 3, "Gd": 10, "Lu": 3, "Hf": 4, "Au": 11, "Pb": 4, "U": 6, "Lr": 3, "Og": 8]
        for (symbol, count) in expected { #expect(details(symbol).valenceElectrons == count, "\(symbol)") }
        // Main groups: the group number, less ten from group 13 on.
        for e in store.elements where [.s, .p].contains(e.block) && e.number != 2 {
            #expect(details(e.symbol).valenceElectrons == (e.group! < 3 ? e.group! : e.group! - 10), "\(e.symbol)")
        }
    }

    @Test func history() {
        #expect(value(details("K").history, "Discovered") == "1702, Georg Ernst Stahl")
        #expect(value(details("K").history, "Isolated") == "1807, Humphry Davy")
        #expect(value(details("Ni").history, "Isolated") == nil)   // same year: shown once
        #expect(value(details("Au").history, "Known since") == "About 40,000 BC, Earliest humans")
        #expect(value(details("As").history, "Known since")?.hasPrefix("About AD 300") == true)
        #expect(value(details("Og").history, "Discovered")?.hasPrefix("2002, Yuri Oganessian") == true)
        for element in store.elements {
            #expect(element.discoverers != nil, "\(element.symbol)")
            if let isolated = element.isolationYear { #expect(isolated >= element.discoveryYear) }
        }
    }

    @Test func isotopesAndOccurrence() {
        #expect(value(details("Fe").context, "Stable isotopes") == "4")
        #expect(value(details("Fe").context, "Longest-lived isotope") == nil)
        #expect(value(details("Tc").context, "Longest-lived isotope") == "Technetium-97, half-life 4.21 million years")
        #expect(value(details("Bi").context, "Longest-lived isotope") == "Bismuth-209, half-life 2.01 × 10¹⁹ years")
        #expect(["U", "Pu", "Am"].map { value(details($0).context, "In nature") } == ["Primordial", "Trace", "Synthetic"])
    }

    @Test func tilesAreDescribedForVoiceOver() {
        #expect(details("Fe").spokenLabel == "Iron, F e, element 26")
        #expect(details("Fe").spokenValue == "Transition metal, period 4, group 8")
        #expect(details("Ce").spokenValue == "Lanthanide, period 6, f-block")
    }

    @Test @MainActor func opensInThe18ColumnTable() {
        #expect(TableModel().layoutKind == .flat)
    }

    @Test func gapsAndPredictionsSaySo() {
        func row(_ symbol: String, _ label: String) -> ElementDetails.Row { details(symbol).properties.first { $0.label == label }! }
        #expect(row("Og", "Electronegativity (Pauling)").value == "Not measured")
        #expect(row("Ne", "Electronegativity (Pauling)").value == "Not defined")
        #expect(row("Hs", "Density").kind == .predicted && row("Fm", "Melting point").kind == .predicted)
        #expect(row("Fr", "Melting point").kind == .estimated)
        #expect(row("He", "Melting point").value == "None at normal pressure")
        #expect(row("Ar", "Electron affinity").value == "None")
        #expect(row("O", "Electronegativity (Pauling)").value == "3.44" && row("O", "Density").value == "1.308 g/L")
        #expect(row("Fe", "Melting point").value == "1811 K (1538 °C)")
        #expect(row("Fe", "Common oxidation states").value == "+2, +3")
        #expect(row("Fe", "First ionization energy").value == "7.902 eV (762 kJ/mol)" || row("Fe", "First ionization energy").value == "7.903 eV (762 kJ/mol)")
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
