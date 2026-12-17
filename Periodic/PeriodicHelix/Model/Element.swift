/// One chemical element, as stored in `elements.json`.
struct Element: Codable, Hashable, Identifiable, Sendable {
    let number: Int
    let symbol: String
    let name: String
    let atomicMass: Double
    let period: Int
    /// 1–18, or nil for the f-block (La–Yb and Ac–No under the Lu/Lr convention).
    let group: Int?
    /// Block under the Lu/Lr convention. `ColumnMapping` gives the block under either convention.
    let block: Block
    let category: Category
    let electronegativityPauling: Double?
    let atomicRadiusPm: Double?
    let meltingPointK: Double?
    let densityGcm3: Double?
    /// The real ground-state configuration, written out in full (e.g. "1s2 2s2 2p6 3s2 3p6 4s1 3d5").
    let electronConfiguration: String
    /// When it was first observed, or for the ancient elements first used. Negative years are BC.
    let discoveryYear: Int?
    /// When it was first isolated as the pure element, if recorded.
    var isolationYear: Int? = nil

    var id: Int { number }
}
