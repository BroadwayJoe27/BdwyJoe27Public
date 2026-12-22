import SwiftUI

/// The colour key for the current mode (spec §7): swatches for category and block, a gradient bar with
/// its range for a property, plus how many elements have no data and which Group 3 convention is in use.
struct Legend: View {
    let content: LegendContent
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(content.title).font(.caption.weight(.semibold))
            switch content.kind {
            case .swatches(let swatches):
                swatchList(swatches)
            case .gradient(let stops, let low, let high):
                gradient(stops: stops, low: low, high: high)
            }
            if content.noDataCount > 0 {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(TileColoring.noDataColor(dark: colorScheme == .dark).swiftUI.opacity(Double(TileColoring.noDataOpacity)))
                        .frame(width: 12, height: 12)
                    Text("Not measured (\(content.noDataCount))")
                }
                .font(.caption2)
            }
            if content.showsExceptionMark {
                HStack(spacing: 6) {
                    CornerMark().frame(width: 9, height: 9).frame(width: 12, height: 12)
                    Text("Breaks the filling order")
                }
                .font(.caption2)
                .accessibilityElement(children: .combine)
            }
            Text(content.group3Note)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .fixedSize()
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Legend")
    }

    private func swatchList(_ swatches: [LegendContent.Swatch]) -> some View {
        #if os(iOS)
        let perRow = 2   // narrow screen: two columns
        #else
        let perRow = 1
        #endif
        let rows = stride(from: 0, to: swatches.count, by: perRow).map { Array(swatches[$0..<min($0 + perRow, swatches.count)]) }
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { swatch in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3).fill(swatch.color.swiftUI).frame(width: 12, height: 12)
                            Text(swatch.name).lineLimit(1)
                        }
                        .font(.caption2)
                    }
                }
            }
        }
        .fixedSize()
    }

    private func gradient(stops: [RGB], low: String, high: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            RoundedRectangle(cornerRadius: 3)
                .fill(LinearGradient(colors: stops.map(\.swiftUI), startPoint: .leading, endPoint: .trailing))
                .frame(width: 180, height: 10)
            HStack {
                Text(low)
                Spacer()
                if let note = content.scaleNote { Text(note).foregroundStyle(.secondary) }
                Spacer()
                Text(high)
            }
            .font(.caption2.monospacedDigit())
            .frame(width: 180)
        }
    }
}

/// The triangle that marks exceptions, as it looks in a tile's top right corner.
private struct CornerMark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY)])
            path.closeSubpath()
        }
    }
}

/// Picks the colour mode: a toolbar menu on the Mac, inside the ••• menu on iPhone.
struct ColoringPicker: View {
    @Bindable var model: TableModel

    var body: some View {
        Picker(selection: $model.coloring) {
            ForEach(TileColoring.allCases) { coloring in
                Text(coloring.displayName).tag(coloring)
            }
        } label: {
            Label("Color", systemImage: "paintpalette")
        }
    }
}

extension RGB {
    var swiftUI: Color { Color(red: red, green: green, blue: blue) }
}
