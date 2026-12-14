import Foundation

/// The text shown in an element's detail view (spec §8), worked out without any UI so it can be tested.
struct ElementDetails: Sendable {
    struct Row: Hashable, Sendable {
        let label: String
        let value: String
    }

    let element: Element
    let convention: Group3Convention

    var title: String { element.name }
    var subtitle: String { "\(element.symbol) · element \(element.number)" }

    // MARK: Electron configuration

    /// The real ground-state configuration, with superscript counts: "1s² 2s² 2p⁶ …".
    var realConfiguration: String { Self.superscripted(element.electronConfiguration) }

    /// What simple Madelung (Aufbau) filling predicts.
    var idealizedConfiguration: String {
        Self.superscripted(Aufbau.idealizedConfigurationString(atomicNumber: element.number))
    }

    /// True when the real configuration breaks the Aufbau rule (Cr, Cu, Pd, Gd, …).
    var isException: Bool { Aufbau.isException(element) }

    /// The electron this element adds under idealized filling: the one the quantum-number layout places.
    var addedElectron: [Row] {
        let e = Aufbau.addedElectron(atomicNumber: element.number)
        return [
            Row(label: "Subshell", value: "\(e.subshell)"),
            Row(label: "n", value: "\(e.n)"),
            Row(label: "ℓ", value: "\(e.l)"),
            Row(label: "m_ℓ", value: Self.signed(e.ml)),
            Row(label: "m_s", value: e.spinUp ? "+½" : "−½"),
        ]
    }

    // MARK: Facts and properties

    var facts: [Row] {
        let cell = ColumnMapping.cell(for: element, convention: convention)
        return [
            Row(label: "Atomic mass", value: Self.mass(element.atomicMass)),
            Row(label: "Category", value: element.category.displayName),
            Row(label: "Block", value: ColumnMapping.block(forColumn: cell.column).rawValue),
            Row(label: "Period", value: "\(cell.period)"),
            Row(label: "Group", value: ColumnMapping.group(forColumn: cell.column).map(String.init) ?? "None (f-block)"),
            Row(label: "Discovered", value: element.discoveryYear.map(String.init) ?? "Not recorded"),
        ]
    }

    var properties: [Row] {
        [
            Row(label: "Electronegativity", value: element.electronegativityPauling.map { Self.decimal($0, places: 2) } ?? Self.noData),
            Row(label: "Atomic radius", value: element.atomicRadiusPm.map { Self.decimal($0, places: 0) + " pm" } ?? Self.noData),
            Row(label: "Melting point", value: element.meltingPointK.map {
                Self.decimal($0, places: 1) + " K (" + Self.decimal($0 - 273.15, places: 1) + " °C)"
            } ?? Self.noData),
            Row(label: "Density", value: element.densityGcm3.map { Self.decimal($0, places: 3) + " g/cm³" } ?? Self.noData),
        ]
    }

    static let noData = "No data"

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
        value == value.rounded() ? "[\(Int(value))]" : decimal(value, places: 3) + " u"
    }

    static func decimal(_ value: Double, places: Int) -> String {
        var text = String(format: "%.\(places)f", value)
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        return text == "-0" ? "0" : text.replacingOccurrences(of: "-", with: "−")
    }

    static func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : value < 0 ? "−\(-value)" : "0"
    }
}
