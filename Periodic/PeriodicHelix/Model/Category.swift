/// The chemical family used for the default colour mode.
enum Category: String, Codable, CaseIterable, Sendable {
    case alkaliMetal
    case alkalineEarthMetal
    case transitionMetal
    case postTransitionMetal
    case metalloid
    case reactiveNonmetal
    case nobleGas
    case lanthanide
    case actinide
    case unknown

    var displayName: String {
        switch self {
        case .alkaliMetal: "Alkali metal"
        case .alkalineEarthMetal: "Alkaline earth metal"
        case .transitionMetal: "Transition metal"
        case .postTransitionMetal: "Post-transition metal"
        case .metalloid: "Metalloid"
        case .reactiveNonmetal: "Reactive nonmetal"
        case .nobleGas: "Noble gas"
        case .lanthanide: "Lanthanide"
        case .actinide: "Actinide"
        case .unknown: "Unknown properties"
        }
    }
}
