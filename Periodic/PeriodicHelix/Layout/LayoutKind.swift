// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).

/// The layouts the picker offers, in menu and shortcut order (⌘1–⌘7).
enum LayoutKind: String, CaseIterable, Identifiable, Sendable {
    case quantum
    case rings
    case helix
    case longForm
    case flat
    case janet
    case benfey

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .quantum: "Quantum numbers"
        case .rings: "Orbital rings"
        case .helix: "Helix"
        case .longForm: "32-column"
        case .flat: "18-column"
        case .janet: "Left-step"
        case .benfey: "Spiral"
        }
    }

    /// The digit for its ⌘-shortcut.
    var shortcutDigit: Character {
        Character(String(Self.allCases.firstIndex(of: self)! + 1))
    }

    func makeLayout(convention: Group3Convention) -> any TableLayout {
        switch self {
        case .quantum: QuantumNumberLayout()
        case .rings: OrbitalRingLayout(convention: convention)
        case .helix: HelixLayout(convention: convention)
        case .longForm: LongFormLayout(convention: convention)
        case .flat: FlatTableLayout(convention: convention)
        case .janet: JanetLayout()
        case .benfey: BenfeyLayout(convention: convention)
        }
    }
}
