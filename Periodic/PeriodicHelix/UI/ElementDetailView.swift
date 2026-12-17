import SwiftUI

/// Details for the selected element: an inspector on the Mac, a bottom sheet on iPhone (spec §8).
struct ElementDetailView: View {
    let element: Element
    let convention: Group3Convention
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var details: ElementDetails { ElementDetails(element: element, convention: convention) }

    var body: some View {
        Form {
            Section {
                // At the accessibility sizes the name needs the full width, so it goes under the symbol.
                let header = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                header {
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
                rows(details.facts)
            }

            Section {
                configuration("Real", details.realConfiguration)
                configuration("Idealized (Aufbau)", details.idealizedConfiguration)
                if details.isException {
                    Label("Breaks the simple filling order", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else {
                    Label("Follows the simple filling order", systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Electron configuration")
            }

            Section {
                rows(details.addedElectron)
            } header: {
                Text("Added electron")
            } footer: {
                Text("The electron this element adds under idealized filling. It sets the tile's place in the quantum-number layout.")
            }

            Section("Properties") {
                rows(details.properties)
            }
        }
        .formStyle(.grouped)
    }

    private func rows(_ rows: [ElementDetails.Row]) -> some View {
        ForEach(rows, id: \.label) { row in
            LabeledContent(row.label) {
                Text(row.value)
                    .foregroundStyle(row.value == ElementDetails.noData ? .tertiary : .secondary)
                    .textSelection(.enabled)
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
