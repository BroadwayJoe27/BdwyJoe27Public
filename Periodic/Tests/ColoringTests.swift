import Testing
@testable import PeriodicHelix

/// Colour modes and legend (spec §7).
@Suite struct ColoringTests {
    let elements = try! ElementStore.bundled().elements
    var colorizer: TileColorizer { TileColorizer(elements: elements) }

    func element(_ symbol: String) -> Element { elements.first { $0.symbol == symbol }! }

    @Test func viridisRunsDarkToLightWithoutDipping() {
        #expect(Viridis.color(at: 0) == RGB(hex: 0x440154))
        #expect(Viridis.color(at: 1) == RGB(hex: 0xFDE725))
        var previous = -1.0
        for i in 0...50 {
            let l = Viridis.color(at: Double(i) / 50).luminance
            #expect(l > previous)
            previous = l
        }
    }

    @Test func propertyExtremesGetTheEndColours() {
        let c = colorizer
        #expect(c.color(for: element("F"), coloring: .property(.electronegativity), convention: .luLr).rgb == Viridis.color(at: 1))
        #expect(c.color(for: element("Fr"), coloring: .property(.electronegativity), convention: .luLr).rgb == Viridis.color(at: 0))
        // Densest element at the top of the (log) density scale.
        #expect(elements.filter { ElementProperty.density.value(for: $0) != nil }.max { $0.density.value! < $1.density.value! }!.symbol == "Os")
        #expect(c.color(for: element("Os"), coloring: .property(.density), convention: .luLr).rgb == Viridis.color(at: 1))
    }

    @Test func densityUsesALogScale() {
        let range = colorizer.ranges[.density]!
        #expect(range.usesLogScale)
        // Water-like 1 g/cm³ sits well up the scale, not squashed at the bottom with the gases.
        #expect(range.fraction(of: 1) > 0.5)
        #expect(colorizer.ranges[.meltingPoint]!.usesLogScale == false)
    }

    @Test func missingDataIsGreyAndFlagged() {
        let og = colorizer.color(for: element("Og"), coloring: .property(.electronegativity), convention: .luLr)
        #expect(!og.hasData && og.rgb == TileColoring.noDataColor)
        #expect(colorizer.color(for: element("He"), coloring: .property(.electronegativity), convention: .luLr).hasData == false)
        // A prediction isn't a measurement, so it doesn't get a colour on the scale.
        #expect(colorizer.color(for: element("Hs"), coloring: .property(.density), convention: .luLr).hasData == false)
        #expect(colorizer.color(for: element("Og"), coloring: .category, convention: .luLr).hasData)
    }

    @Test func blockColoursFollowTheGroup3Convention() {
        let la = element("La")
        #expect(colorizer.color(for: la, coloring: .block, convention: .luLr).rgb == TileColoring.blockColors[.f])
        #expect(colorizer.color(for: la, coloring: .block, convention: .laAc).rgb == TileColoring.blockColors[.d])
    }

    @Test func legendMatchesTheMode() {
        let category = LegendContent(coloring: .category, layoutID: "helix", convention: .luLr, elements: elements, colorizer: colorizer)
        if case .swatches(let swatches) = category.kind { #expect(swatches.count == 10) } else { Issue.record("expected swatches") }
        #expect(!category.showsExceptionMark)
        #expect(category.group3Note == Group3Convention.luLr.displayName)

        let density = LegendContent(coloring: .property(.density), layoutID: "quantum", convention: .luLr, elements: elements, colorizer: colorizer)
        #expect(density.scaleNote == "log scale")
        #expect(density.showsExceptionMark)
        #expect(density.noDataCount > 0)
        #expect(density.group3Note.contains("filling order"))
        if case .gradient(_, let low, let high) = density.kind {
            #expect(low == "0.00008" && !high.isEmpty)
            #expect(density.title == "Density (g/cm³)")
        } else { Issue.record("expected a gradient") }
    }

    @Test func labelsStayReadable() {
        #expect(Viridis.color(at: 0).prefersDarkText == false)   // dark purple: light text
        #expect(Viridis.color(at: 1).prefersDarkText)            // yellow: dark text
        #expect(TileColoring.noDataColor(dark: false).prefersDarkText)
        #expect(!TileColoring.noDataColor(dark: true).prefersDarkText)
        for colour in TileColoring.categoryColors.values { #expect(colour.prefersDarkText) }
    }

    @Test func everyModeIsListed() {
        #expect(TileColoring.allCases.count == 6)
        #expect(Set(TileColoring.allCases.map(\.id)).count == 6)
    }
}
