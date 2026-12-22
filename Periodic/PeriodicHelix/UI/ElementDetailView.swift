import SwiftUI

/// Details for the selected element: an inspector on the Mac, a bottom sheet on iPhone (spec §8).
/// The essentials come first and are always visible; properties sit in a section that opens.
/// Selecting any row shows where its value comes from.
struct ElementDetailView: View {
    let element: Element
    let convention: Group3Convention
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("showProperties") private var showProperties = false
    /// The row whose source is showing.
    @State private var openRow: String?

    private var details: ElementDetails { ElementDetails(element: element, convention: convention) }

    var body: some View {
        Form {
            Section {
                header
                sideBySide(details.place)
                rows(details.summary)
            }

            Section("Electrons") {
                rows([ElementDetails.Row(label: "Valence electrons", value: "\(details.valenceElectrons)",
                                         kind: details.configurationKind, source: "aufbau",
                                         note: "Those outside the noble-gas core, leaving out a filled f subshell once a d or p subshell is in use, and a filled d subshell once a p subshell is. Conventions differ for the d- and f-blocks.")])
                VStack(alignment: .leading, spacing: 8) {
                    Text("Last electron added: \(details.addedSubshell)").font(.subheadline)
                    sideBySide(details.addedElectron)
                    Text("Under idealized (Aufbau) filling, which sets the tile’s place in the quantum-number and left-step layouts.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                configuration("Full configuration", details.realConfiguration)
                if details.isException {
                    configuration("Idealized (Aufbau)", details.idealizedConfiguration)
                    Label(element.number >= 104 ? "Predicted to break the filling order" : "Breaks the filling order",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else {
                    Label(element.number >= 104 ? "Predicted to follow the filling order" : "Follows the filling order",
                          systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                // Not a DisclosureGroup: on the Mac only its small triangle can be clicked.
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showProperties.toggle() }
                } label: {
                    HStack {
                        Text("Properties").fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .rotationEffect(.degrees(showProperties ? 90 : 0))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Properties")
                .accessibilityValue(showProperties ? "Expanded" : "Collapsed")
                if showProperties { rows(details.properties) }
            }

            Section {
                rows(details.context)
            } header: {
                Text("History and occurrence")
            } footer: {
                Text("Select any row to see its source.")
            }
        }
        .formStyle(.grouped)
        .onChange(of: element.number) { openRow = nil }
    }

    private var header: some View {
        // At the accessibility sizes the name needs the full width, so it goes under the symbol.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return layout {
            Text(element.symbol)
                .font(.system(.largeTitle, design: .rounded).bold())
            VStack(alignment: .leading, spacing: 2) {
                Text(details.title).font(.title2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("Element \(element.number)").foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Short facts in equal columns, or stacked at the accessibility sizes.
    private func sideBySide(_ rows: [ElementDetails.Row]) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(rows, id: \.label) { row in
                VStack(alignment: stacked ? .leading : .center, spacing: 2) {
                    Text(row.value).font(.headline)
                    Text(Self.subscripted(row.label)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// "m_ℓ" with a real subscript.
    private static func subscripted(_ label: String) -> AttributedString {
        let parts = label.split(separator: "_")
        guard parts.count == 2 else { return AttributedString(label) }
        var lower = AttributedString(String(parts[1]))
        lower.baselineOffset = -3
        return AttributedString(String(parts[0])) + lower
    }

    private func rows(_ rows: [ElementDetails.Row]) -> some View {
        ForEach(rows, id: \.label) { row in
            DetailRow(row: row, isOpen: openRow == row.label) {
                withAnimation(.easeInOut(duration: 0.2)) { openRow = openRow == row.label ? nil : row.label }
            }
        }
    }

    private func configuration(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Text(value)
                .font(.body.monospaced())
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A label and value; selecting it opens a note and the value's source underneath.
/// Estimated and predicted values are italic with a tag, so they can't be taken for measurements.
private struct DetailRow: View {
    let row: ElementDetails.Row
    let isOpen: Bool
    let toggle: () -> Void

    private var tag: String? {
        switch row.kind {
        case .estimated: "estimated"
        case .predicted: "predicted"
        default: nil
        }
    }
    private var isMissing: Bool { [.notMeasured, .noValue, .notApplicable].contains(row.kind) }
    private var source: DataSource? { row.source.flatMap { DataSource.all[$0] } }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: toggle) {
                // Side by side if that fits on one line, otherwise the value goes underneath.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(row.label)
                        Spacer(minLength: 0)
                        value(alignment: .trailing)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.label)
                        value(alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Hides the source" : "Shows the source")
            .contextMenu { Button("Copy") { copy(row.value) } }

            if isOpen {
                VStack(alignment: .leading, spacing: 4) {
                    if let note = row.note { Text(note) }
                    if let source {
                        if let url = source.url {
                            Link("Source: \(source.title)", destination: url).foregroundStyle(.tint)
                        } else {
                            Text("Source: \(source.title)")
                        }
                        Text(source.detail)
                    } else if isMissing {
                        Text(row.kind == .notMeasured ? "Too few atoms have been made, or they decay too fast, to measure this."
                                                      : "None of the app’s sources lists a value.")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func value(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            Text(row.value)
                .italic(tag != nil)
                .foregroundStyle(isMissing ? .tertiary : .secondary)
                .multilineTextAlignment(.leading)
            if let tag {
                Text(tag)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .overlay(Capsule().strokeBorder(.orange, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
            }
        }
    }

    private func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
