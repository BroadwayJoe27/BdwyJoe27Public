import SwiftUI

/// An invisible accessible element over every tile (spec §11 M8), so VoiceOver, Voice Control and Switch
/// Control can find and open them. RealityKit's `AccessibilityComponent` isn't picked up in a
/// `RealityView` with a virtual camera, so this is done in SwiftUI. Touches pass straight through.
struct TileAccessibilityLayer: View {
    let model: TableModel

    var body: some View {
        if let store = model.store {
            let marksExceptions = TileColoring.fillingOrderLayouts.contains(model.layoutKind.rawValue)
            ZStack(alignment: .topLeading) {
                ForEach(Array(zip(store.elements, model.tileFrames)), id: \.0.number) { element, frame in
                    let details = ElementDetails(element: element, convention: model.convention)
                    let selected = model.selectedNumber == element.number
                    Color.clear
                        .frame(width: frame.width, height: frame.height)
                        .accessibilityElement()
                        .accessibilityLabel(details.spokenLabel)
                        .accessibilityValue(details.spokenValue + (marksExceptions ? details.spokenException : ""))
                        .accessibilityHint(selected ? "Closes the details" : "Shows the details")
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                        .accessibilitySortPriority(Double(-element.number))   // read in order of atomic number
                        .accessibilityAction { model.selectedNumber = selected ? nil : element.number }
                        .offset(x: frame.minX, y: frame.minY)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Periodic table, \(model.layoutKind.displayName)")
        }
    }
}
