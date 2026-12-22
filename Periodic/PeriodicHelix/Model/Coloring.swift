import Foundation

// Colour modes and the legend (spec §7), worked out without RealityKit or SwiftUI so they can be tested.

/// An sRGB colour, hashable so tiles of the same colour can share one material.
struct RGB: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    func mixed(with other: RGB, _ t: Double) -> RGB {
        RGB(red: red + (other.red - red) * t, green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t)
    }

    /// WCAG relative luminance, 0 (black) to 1 (white).
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// Whether dark text reads better than light text on this colour (higher WCAG contrast).
    var prefersDarkText: Bool {
        let dark = 0.0045, light = 0.95   // luminance of the two label colours
        return (luminance + 0.05) / (dark + 0.05) >= (light + 0.05) / (luminance + 0.05)
    }
}

/// A measured property that can colour the tiles as a gradient.
enum ElementProperty: String, CaseIterable, Sendable {
    case electronegativity
    case atomicRadius
    case meltingPoint
    case density

    var displayName: String {
        switch self {
        case .electronegativity: "Electronegativity"
        case .atomicRadius: "Covalent radius"
        case .meltingPoint: "Melting point"
        case .density: "Density"
        }
    }

    var unit: String {
        switch self {
        case .electronegativity: ""
        case .atomicRadius: "pm"
        case .meltingPoint: "K"
        case .density: "g/cm³"
        }
    }

    /// The value to colour by. Predictions for elements never made in visible amounts are left out, so
    /// they can't pass for measurements or stretch the scale (hassium's density would top it).
    func value(for element: Element) -> Double? {
        let sourced = switch self {
        case .electronegativity: element.electronegativity
        case .atomicRadius: element.covalentRadius
        case .meltingPoint: element.meltingPoint
        case .density: element.density
        }
        return sourced.kind == .predicted ? nil : sourced.value
    }

    /// Densities run from hydrogen gas (0.00009) to osmium (22.6), so a linear scale would paint every
    /// gas the same colour. A log scale spreads them out.
    var usesLogScale: Bool { self == .density }

    /// e.g. "Density (g/cm³)".
    var titleWithUnit: String { unit.isEmpty ? displayName : "\(displayName) (\(unit))" }

    /// A value written for the legend, without its unit, e.g. "0.79" or "3,695".
    func format(_ value: Double) -> String {
        let places = switch self {
        case .electronegativity: 2
        case .density: value < 0.01 ? 5 : value < 1 ? 3 : 1
        case .meltingPoint: value < 10 ? 2 : 0   // for gases that freeze near absolute zero
        case .atomicRadius: 0
        }
        return ElementDetails.decimal(value, places: places)
    }
}

/// The span of a property over the elements that have data, and where a value falls in it.
struct PropertyRange: Sendable, Equatable {
    let min: Double
    let max: Double
    let usesLogScale: Bool

    init?(_ property: ElementProperty, elements: [Element]) {
        let values = elements.compactMap(property.value(for:)).filter { !property.usesLogScale || $0 > 0 }
        guard let low = values.min(), let high = values.max(), high > low else { return nil }
        min = low
        max = high
        usesLogScale = property.usesLogScale
    }

    /// 0 at the smallest value, 1 at the largest.
    func fraction(of value: Double) -> Double {
        let t = usesLogScale ? (log10(value) - log10(min)) / (log10(max) - log10(min)) : (value - min) / (max - min)
        return Swift.min(Swift.max(t, 0), 1)
    }
}

/// Matplotlib's viridis: perceptually even, readable in greyscale and by most colour-blind viewers.
enum Viridis {
    static let stops: [RGB] = [0x440154, 0x472C7A, 0x3B528B, 0x2C728E, 0x21918C,
                               0x28AE80, 0x5EC962, 0xADDC30, 0xFDE725].map(RGB.init(hex:))

    static func color(at t: Double) -> RGB {
        let x = Swift.min(Swift.max(t, 0), 1) * Double(stops.count - 1)
        let i = Swift.min(Int(x), stops.count - 2)
        return stops[i].mixed(with: stops[i + 1], x - Double(i))
    }
}

/// How tiles are coloured (spec §7). Named `TileColoring`, not `ColorScheme`, to avoid SwiftUI's type.
enum TileColoring: Hashable, Sendable, CaseIterable, Identifiable {
    case category
    case block
    case property(ElementProperty)

    static let allCases: [TileColoring] = [.category, .block] + ElementProperty.allCases.map { .property($0) }

    var id: String {
        switch self {
        case .category: "category"
        case .block: "block"
        case .property(let property): property.rawValue
        }
    }

    var displayName: String {
        switch self {
        case .category: "Category"
        case .block: "Block"
        case .property(let property): property.displayName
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

    /// Neutral grey for elements with no data in a property mode (they are also drawn faded).
    static let noDataColor = RGB(hex: 0xB9BDC4)
    /// Faded on black, a light tile with dark text would be unreadable, so dark mode uses a darker grey,
    /// which gets light text.
    static func noDataColor(dark: Bool) -> RGB { dark ? RGB(hex: 0x6B7078) : noDataColor }
    static let noDataOpacity: Float = 0.4

    /// Layouts that place tiles by idealized filling, and so mark the elements that break it.
    static let fillingOrderLayouts: Set = ["quantum", "janet"]
}

/// Colours every element for a mode, using property ranges measured once from the data.
struct TileColorizer: Sendable {
    let ranges: [ElementProperty: PropertyRange]

    init(elements: [Element]) {
        var ranges: [ElementProperty: PropertyRange] = [:]
        for property in ElementProperty.allCases {
            ranges[property] = PropertyRange(property, elements: elements)
        }
        self.ranges = ranges
    }

    /// The tile colour, and whether the element has data for the mode (false only for missing properties).
    func color(for element: Element, coloring: TileColoring, convention: Group3Convention) -> (rgb: RGB, hasData: Bool) {
        switch coloring {
        case .category:
            return (TileColoring.categoryColors[element.category]!, true)
        case .block:
            return (TileColoring.blockColors[ColumnMapping.block(forAtomicNumber: element.number, convention: convention)]!, true)
        case .property(let property):
            guard let value = property.value(for: element), let range = ranges[property],
                  !(property.usesLogScale && value <= 0) else {
                return (TileColoring.noDataColor, false)
            }
            return (Viridis.color(at: range.fraction(of: value)), true)
        }
    }
}

/// What the legend shows for a mode (spec §7: "Show a legend that matches the current mode").
struct LegendContent: Sendable, Equatable {
    struct Swatch: Sendable, Equatable, Hashable {
        let name: String
        let color: RGB
    }

    enum Kind: Sendable, Equatable {
        case swatches([Swatch])
        case gradient(stops: [RGB], low: String, high: String)
    }

    let title: String
    let kind: Kind
    /// Shown for property modes: how many elements are greyed out.
    let noDataCount: Int
    /// e.g. "log scale".
    let scaleNote: String?
    /// Which Group 3 convention the current layout uses.
    let group3Note: String
    /// Whether the current layout marks elements that break the filling order.
    let showsExceptionMark: Bool

    init(coloring: TileColoring, layoutID: String, convention: Group3Convention, elements: [Element],
         colorizer: TileColorizer) {
        switch coloring {
        case .category:
            title = coloring.displayName
            kind = .swatches(Category.allCases.map { Swatch(name: $0.displayName, color: TileColoring.categoryColors[$0]!) })
            noDataCount = 0
            scaleNote = nil
        case .block:
            title = coloring.displayName
            kind = .swatches(Block.allCases.map { Swatch(name: "\($0.rawValue)-block", color: TileColoring.blockColors[$0]!) })
            noDataCount = 0
            scaleNote = nil
        case .property(let property):
            title = property.titleWithUnit
            if let range = colorizer.ranges[property] {
                kind = .gradient(stops: Viridis.stops, low: property.format(range.min), high: property.format(range.max))
            } else {
                kind = .gradient(stops: Viridis.stops, low: "", high: "")
            }
            noDataCount = elements.filter { !colorizer.color(for: $0, coloring: coloring, convention: convention).hasData }.count
            scaleNote = property.usesLogScale ? "log scale" : nil
        }
        showsExceptionMark = TileColoring.fillingOrderLayouts.contains(layoutID)
        group3Note = showsExceptionMark
            ? "Group 3 here follows filling order (Sc, Y, Lu, Lr)"
            : convention.displayName
    }
}
