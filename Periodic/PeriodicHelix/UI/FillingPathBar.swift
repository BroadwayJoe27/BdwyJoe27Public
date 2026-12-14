import SwiftUI

/// Play/pause, a scrubber for Z = 1…118, speed, and a caption naming the subshell being filled
/// (spec §6.8). Shown at the bottom of the view while the filling path is on.
struct FillingPathBar: View {
    @Bindable var model: TableModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            caption
            HStack(spacing: 12) {
                Button {
                    model.togglePlaying()
                } label: {
                    Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                        .frame(width: 24, height: 24)
                }
                .accessibilityLabel(model.isPlaying ? "Pause" : "Play filling order")

                Slider(value: zBinding, in: 1...Double(FillingPlayback.range.upperBound), step: 1)
                    .accessibilityLabel("Atomic number")
                    .accessibilityValue("\(model.fillingNumber)")

                Picker("Speed", selection: $model.playbackSpeed) {
                    ForEach(FillingPlayback.speeds, id: \.self) { speed in
                        Text(Self.speedText(speed)).tag(speed)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()

                Button {
                    model.showFillingPath = false
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Hide filling path")
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(12)
    }

    private var caption: some View {
        let z = model.fillingNumber
        let element = model.fillingElement
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(element?.symbol ?? "").bold()
                Text("\(element?.name ?? "") (\(z))")
                Text("·").foregroundStyle(.secondary)
                Text(FillingCaption.step(atomicNumber: z))
                    .bold()
                    .foregroundStyle(FillingCaption.startsSubshell(atomicNumber: z) ? Color.pink : Color.primary)
            }
            Text(ElementDetails.superscripted(Aufbau.idealizedConfigurationString(atomicNumber: z)))
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var zBinding: Binding<Double> {
        Binding(get: { Double(model.fillingNumber) },
                set: { model.scrubFillingPath(to: Int($0.rounded())) })
    }

    static func speedText(_ speed: Double) -> String {
        speed == 0.5 ? "0.5×" : "\(Int(speed))×"
    }
}

/// Toggles for the guides and the filling path: toolbar buttons on the Mac, menu items on iPhone.
struct OverlayToggles: View {
    @Bindable var model: TableModel

    var body: some View {
        Toggle(isOn: $model.showGuides) {
            Label("Guides", systemImage: "circle.dashed")
        }
        .help("Show shell spheres, subshell rings and group rays")
        Toggle(isOn: $model.showFillingPath) {
            Label("Filling Path", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
        }
        .help("Trace the elements in order of atomic number")
    }
}
