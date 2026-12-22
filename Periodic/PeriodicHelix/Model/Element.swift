/// How sure a value is, or why there isn't one.
enum ValueKind: String, Codable, Sendable {
    case measured
    /// Extrapolated or calculated for an element that is otherwise well known.
    case estimated
    /// Calculated for an element never made in visible amounts (fermium and beyond).
    case predicted
    /// Nobody has measured it.
    case notMeasured
    /// None of our sources gives one.
    case noValue
    /// The property doesn't exist for this element; the note says why.
    case notApplicable
}

/// A value from `elements.json`, with where it came from.
struct Sourced<Value: Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    var value: Value?
    var kind: ValueKind = .measured
    /// A key into `sources.json`.
    var source: String?
    var note: String?

    init(value: Value? = nil, kind: ValueKind = .measured, source: String? = nil, note: String? = nil) {
        self.value = value
        self.kind = kind
        self.source = source
        self.note = note
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        value = try container.decodeIfPresent(Value.self, forKey: .value)
        kind = try container.decodeIfPresent(ValueKind.self, forKey: .kind) ?? .measured
        source = try container.decodeIfPresent(String.self, forKey: .source)
        note = try container.decodeIfPresent(String.self, forKey: .note)
    }
}

/// A substance's state at 25 °C and normal pressure.
enum Phase: String, Codable, Sendable {
    case solid, liquid, gas
}

/// Whether an element is found in nature.
enum Occurrence: String, Codable, Sendable {
    /// Here since the Earth formed.
    case primordial
    /// Only traces, made by the decay of other elements or by natural nuclear reactions.
    case trace
    /// Only made artificially.
    case synthetic
}

struct LongestLivedIsotope: Codable, Hashable, Sendable {
    let massNumber: Int
    /// Written out: "4.21 million years".
    let halfLife: String
}

/// One chemical element, as stored in `elements.json` (built by `Tools/build_element_data.py`).
struct Element: Codable, Hashable, Identifiable, Sendable {
    let number: Int
    var symbol: String
    let name: String
    var period: Int
    /// 1–18, or nil for the f-block (La–Yb and Ac–No under the Lu/Lr convention).
    let group: Int?
    /// Block under the Lu/Lr convention. `ColumnMapping` gives the block under either convention.
    let block: Block
    let category: Category
    /// The real ground-state configuration, written out in full (e.g. "1s2 2s2 2p6 3s2 3p6 4s1 3d5").
    let electronConfiguration: String

    /// Standard atomic weight, or the mass number of the longest-lived isotope where there is none.
    let atomicMass: Sourced<Double>
    let phase: Sourced<Phase>
    /// Pauling scale.
    let electronegativity: Sourced<Double>
    /// Radii in picometres.
    let covalentRadius: Sourced<Double>
    let vanDerWaalsRadius: Sourced<Double>
    /// First ionization energy and electron affinity in electronvolts.
    let ionizationEnergy: Sourced<Double>
    let electronAffinity: Sourced<Double>
    let oxidationStates: Sourced<[Int]>
    /// In kelvins, at normal pressure unless the note says otherwise.
    let meltingPoint: Sourced<Double>
    let boilingPoint: Sourced<Double>
    /// In g/cm³, near 25 °C.
    let density: Sourced<Double>

    /// When it was first observed, or for the ancient elements first used. Negative years are BC.
    let discoveryYear: Int
    let discoverers: String?
    /// When it was first isolated as the pure element, if recorded.
    let isolationYear: Int?
    let isolators: String?
    let nameOrigin: String
    let occurrence: Occurrence
    /// Mass numbers of the stable isotopes.
    let stableIsotopes: [Int]
    /// Only for elements with no stable isotope.
    let longestLivedIsotope: LongestLivedIsotope?

    var id: Int { number }
}
