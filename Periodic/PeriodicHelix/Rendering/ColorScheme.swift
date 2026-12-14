import RealityKit

/// How tiles are coloured (spec §7). The property gradients arrive in Milestone 7.
/// Named `TileColoring` rather than `ColorScheme` so it doesn't clash with SwiftUI's `ColorScheme`.
enum TileColoring: String, CaseIterable, Sendable {
    case category
    case block

    var displayName: String {
        switch self {
        case .category: "Category"
        case .block: "Block"
        }
    }

    func color(for element: Element, convention: Group3Convention = .luLr) -> RGB {
        switch self {
        case .category: Self.categoryColors[element.category]!
        case .block: Self.blockColors[ColumnMapping.block(forAtomicNumber: element.number, convention: convention)]!
        }
    }

    static let categoryColors: [Category: RGB] = [
        .alkaliMetal: RGB(hex: 0xFF7A59), .alkalineEarthMetal: RGB(hex: 0xFFC145),
        .transitionMetal: RGB(hex: 0x7FB7FF), .postTransitionMetal: RGB(hex: 0x8FD6C1),
        .metalloid: RGB(hex: 0xC9E27A), .reactiveNonmetal: RGB(hex: 0x7EE8A8),
        .nobleGas: RGB(hex: 0x6FDCF0), .lanthanide: RGB(hex: 0xC3A3FF),
        .actinide: RGB(hex: 0xF6A0C8), .unknown: RGB(hex: 0xB9C0CC),
    ]

    static let blockColors: [Block: RGB] = [
        .s: RGB(hex: 0xFF7A59), .p: RGB(hex: 0xFFC145), .d: RGB(hex: 0x7FB7FF), .f: RGB(hex: 0xC3A3FF),
    ]
}

/// An sRGB colour, hashable so tiles of the same colour can share one material.
struct RGB: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    var platformColor: SimpleMaterial.Color {
        SimpleMaterial.Color(red: red, green: green, blue: blue, alpha: 1)
    }
}
