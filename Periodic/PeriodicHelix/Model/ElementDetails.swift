import Foundation

/// The text shown in an element's detail view (spec §8), worked out without any UI so it can be tested.
struct ElementDetails: Sendable {
    struct Row: Hashable, Sendable {
        let label: String
        let value: String
        var kind: ValueKind = .measured
        /// A key into `DataSource.all`.
        var source: String? = nil
        var note: String? = nil
    }

    let element: Element
    let convention: Group3Convention

    var title: String { element.name }

    // MARK: Electron configuration

    /// The real ground-state configuration, with superscript counts: "1s² 2s² 2p⁶ …".
    var realConfiguration: String { Self.superscripted(element.electronConfiguration) }

    /// What simple Madelung (Aufbau) filling predicts.
    var idealizedConfiguration: String {
        Self.superscripted(Aufbau.idealizedConfigurationString(atomicNumber: element.number))
    }

    /// True when the real configuration breaks the Aufbau rule (Cr, Cu, Pd, Gd, …).
    var isException: Bool { Aufbau.isException(element) }

    /// The real configuration with its noble-gas core shortened: "[Ar] 4s² 3d⁶". The core is always an
    /// earlier noble gas, so neon itself is "[He] 2s² 2p⁶".
    var shortConfiguration: String {
        guard let core else { return realConfiguration }
        let coreTerms = Set(Aufbau.idealizedConfigurationString(atomicNumber: core.number).split(separator: " "))
        let rest = element.electronConfiguration.split(separator: " ").filter { !coreTerms.contains($0) }
        return "[\(core.symbol)] " + Self.superscripted(rest.joined(separator: " "))
    }

    private static let nobleGases: [(number: Int, symbol: String)] = [(2, "He"), (10, "Ne"), (18, "Ar"), (36, "Kr"), (54, "Xe"), (86, "Rn")]
    private var core: (number: Int, symbol: String)? { Self.nobleGases.last(where: { $0.number < element.number }) }

    /// Beyond hassium no ground state has been measured or evaluated by NIST; from rutherfordium on they are calculated.
    var configurationKind: ValueKind { element.number >= 104 ? .predicted : .measured }

    /// Electrons outside the noble-gas core, leaving out a filled f subshell once a d or p subshell is in use,
    /// and a filled d subshell once a p subshell is. Conventions differ for the d- and f-blocks.
    var valenceElectrons: Int {
        guard let counts = Aufbau.parse(configuration: element.electronConfiguration) else { return 0 }
        let coreShells = core.map { Set(Aufbau.idealizedConfiguration(atomicNumber: $0.number).map(\.subshell)) } ?? []
        let outer = counts.filter { !coreShells.contains($0.key) }
        let hasP = outer.keys.contains { $0.l == 1 }, hasD = outer.keys.contains { $0.l == 2 }
        return outer.reduce(0) { total, term in
            let filled = term.value == term.key.capacity
            if filled && ((term.key.l == 3 && (hasD || hasP)) || (term.key.l == 2 && hasP)) { return total }
            return total + term.value
        }
    }

    /// The electron this element adds under idealized filling: the one the quantum-number layout places.
    var addedElectron: [Row] {
        let e = Aufbau.addedElectron(atomicNumber: element.number)
        return [
            Row(label: "n", value: "\(e.n)"),
            Row(label: "ℓ", value: "\(e.l)"),
            Row(label: "m_ℓ", value: Self.signed(e.ml)),
            Row(label: "m_s", value: e.spinUp ? "+½" : "−½"),
        ]
    }
    var addedSubshell: String { "\(Aufbau.addedElectron(atomicNumber: element.number).subshell)" }

    // MARK: Always visible

    var massText: String { Self.mass(element.atomicMass.value ?? 0) }

    /// Block, period and group, shown side by side.
    var place: [Row] {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        return [
            Row(label: "Block", value: ColumnMapping.block(forAtomicNumber: element.number, convention: convention).rawValue),
            Row(label: "Period", value: "\(cell.period)"),
            Row(label: "Group", value: ColumnMapping.group(forColumn: cell.column).map(String.init) ?? "None"),
        ]
    }

    var summary: [Row] {
        [
            Row(label: "Molar mass", value: massText, source: element.atomicMass.source, note: element.atomicMass.note),
            Row(label: "Ground state", value: shortConfiguration, kind: configurationKind, source: "nistASD",
                note: element.number > 108 ? "Not in NIST’s tables: calculated values, as listed by Periodic-Table-JSON and PubChem" : nil),
            row("Phase at 25 °C", element.phase) { $0.rawValue.capitalized },
            Row(label: "Category", value: element.category.displayName, source: "periodicTableJSON"),
        ]
    }

    // MARK: Properties

    var properties: [Row] {
        [
            row("Electronegativity (Pauling)", element.electronegativity) { Self.decimal($0, places: 2) },
            row("Covalent radius", element.covalentRadius) { Self.decimal($0, places: 0) + " pm" },
            row("Van der Waals radius", element.vanDerWaalsRadius) { Self.decimal($0, places: 0) + " pm" },
            row("First ionization energy", element.ionizationEnergy, Self.energy),
            row("Electron affinity", element.electronAffinity, Self.energy),
            row("Common oxidation states", element.oxidationStates) { $0.map(Self.signed).joined(separator: ", ") },
            row("Melting point", element.meltingPoint, Self.temperature),
            row("Boiling point", element.boilingPoint, Self.temperature),
            row("Density", element.density, Self.density),
        ]
    }

    /// A row for a sourced value, saying plainly why when there isn't one.
    private func row<V>(_ label: String, _ sourced: Sourced<V>, _ format: (V) -> String) -> Row {
        let text: String
        var note = sourced.note
        if let value = sourced.value {
            text = format(value)
        } else {
            switch sourced.kind {
            case .notMeasured: text = "Not measured"
            case .notApplicable:
                // The note reads "None: why" or "None at normal pressure: why".
                let parts = (sourced.note ?? "None").split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                text = parts[0]
                note = parts.count > 1 ? parts[1].prefix(1).uppercased() + parts[1].dropFirst() : nil
            default: text = "No value in our sources"
            }
        }
        return Row(label: label, value: text, kind: sourced.kind, source: sourced.source, note: note)
    }

    // MARK: Context

    var context: [Row] {
        var rows = history
        rows.append(Row(label: "Name", value: element.nameOrigin, source: "wikipediaEtymology"))
        let occurrence = switch element.occurrence {
        case .primordial: ("Primordial", "Here since the Earth formed")
        case .trace: ("Trace", "Only traces occur naturally, made by radioactive decay and other nuclear reactions")
        case .synthetic: ("Synthetic", "Only made artificially")
        }
        rows.append(Row(label: "In nature", value: occurrence.0, source: "nubase", note: occurrence.1))
        let stable = element.stableIsotopes
        rows.append(Row(label: "Stable isotopes", value: stable.isEmpty ? "None" : "\(stable.count)", source: "nubase",
                        note: stable.isEmpty ? nil : stable.map { "\(element.name)-\($0)" }.joined(separator: ", ")))
        if let isotope = element.longestLivedIsotope {
            rows.append(Row(label: "Longest-lived isotope", value: "\(element.name)-\(isotope.massNumber), half-life \(isotope.halfLife)",
                            source: "nubase", note: element.number >= 104 ? "Known from only a few atoms, so uncertain" : nil))
        }
        return rows
    }

    /// When it was discovered and by whom, and isolated if that was a different year.
    /// Elements in use before modern chemistry (up to bismuth, about 1500) say "Known since" instead.
    var history: [Row] {
        func text(_ year: String, _ who: String?) -> String { who.map { "\(year), \($0)" } ?? year }
        let year = element.discoveryYear, source = "wikipediaTimeline"
        if year <= 1500 {
            let when = year < 0 ? "\(Self.grouped(-year)) BC" : year < 1000 ? "AD \(year)" : "\(year)"
            return [Row(label: "Known since", value: text("About \(when)", element.discoverers), source: source)]
        }
        var rows = [Row(label: "Discovered", value: text(String(year), element.discoverers), source: source)]
        if let isolated = element.isolationYear, isolated != year {
            rows.append(Row(label: "Isolated", value: text(String(isolated), element.isolators), source: source))
        }
        return rows
    }

    /// What VoiceOver says for the element's tile: "Iron, Fe, element 26", then "Transition metal, …".
    var spokenLabel: String { "\(element.name), \(element.symbol.map(String.init).joined(separator: " ")), element \(element.number)" }
    var spokenValue: String {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        let group = ColumnMapping.group(forColumn: cell.column).map { "group \($0)" } ?? "f-block"
        return "\(element.category.displayName), period \(cell.period), \(group)"
    }
    /// Added in the layouts that mark exceptions.
    var spokenException: String { isException ? ", breaks the filling order" : "" }

    // MARK: Formatting

    /// "1s2 2s2 2p6" → "1s² 2s² 2p⁶".
    static func superscripted(_ configuration: String) -> String {
        configuration.split(separator: " ").map { term -> String in
            guard term.count >= 3 else { return String(term) }
            return String(term.prefix(2)) + term.dropFirst(2).map { superscriptDigits[$0] ?? String($0) }.joined()
        }.joined(separator: " ")
    }

    private static let superscriptDigits: [Character: String] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
    ]

    /// Whole-number masses (most synthetic elements) are mass numbers of the longest-lived isotope.
    static func mass(_ value: Double) -> String {
        value == value.rounded() ? "[\(Int(value))]" : decimal(value, places: 3) + " g/mol"
    }

    /// "7.902 eV (762 kJ/mol)".
    static func energy(_ electronvolts: Double) -> String {
        "\(decimal(electronvolts, places: 3)) eV (\(decimal(electronvolts * 96.4853, places: electronvolts < 0.2 ? 1 : 0)) kJ/mol)"
    }

    /// "1811 K (1538 °C)". Values recorded in whole degrees Celsius end in .15 K, which isn't real precision.
    static func temperature(_ kelvins: Double) -> String {
        let celsius = kelvins - 273.15
        let wholeDegrees = abs(celsius - celsius.rounded()) < 0.001
        return "\(decimal(kelvins, places: wholeDegrees ? 0 : 1)) K (\(decimal(celsius, places: 1)) °C)"
    }

    /// Gases read better per litre: "1.31 g/L".
    static func density(_ value: Double) -> String {
        value < 0.02 ? "\(decimal(value * 1000, places: 3)) g/L" : "\(decimal(value, places: 3)) g/cm³"
    }

    static func decimal(_ value: Double, places: Int) -> String {
        var text = String(format: "%.\(places)f", value)
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        return text == "-0" ? "0" : text.replacingOccurrences(of: "-", with: "−")
    }

    /// 40000 → "40,000"; four-digit years stay plain: 5000.
    static func grouped(_ value: Int) -> String {
        value < 10_000 ? "\(value)" : "\(value / 1000)," + String(format: "%03d", value % 1000)
    }

    static func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : value < 0 ? "−\(-value)" : "0"
    }
}
