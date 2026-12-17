import SwiftUI

/// The layout picker: a toolbar segmented control on the Mac, a menu on iPhone (spec §8).
struct LayoutPicker: View {
    @Bindable var model: TableModel

    var body: some View {
        Picker("Layout", selection: $model.layoutKind) {
            ForEach(LayoutKind.allCases) { kind in
                Text(kind.displayName).tag(kind)
            }
        }
        #if os(macOS)
        .pickerStyle(.segmented)
        #else
        .pickerStyle(.menu)
        #endif
    }
}

/// Controls laid over the 3D view: on iPhone the layout menu and view options at the top; on both,
/// the filling-path bar at the bottom while it is on. The Mac's other controls are in the toolbar.
struct ControlsView: View {
    @Bindable var model: TableModel

    var body: some View {
        VStack {
            #if os(iOS)
            HStack(spacing: 8) {
                LayoutPicker(model: model)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .background(.regularMaterial, in: Capsule())
                Menu {
                    ColoringPicker(model: model)
                        .pickerStyle(.menu)
                    OverlayToggles(model: model)
                    Toggle(isOn: $model.showLegend) { Label("Legend", systemImage: "list.bullet.rectangle") }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 36, height: 36)
                        .background(.regularMaterial, in: Circle())
                }
                .accessibilityLabel("View options")
            }
            .padding(.top, 8)
            #endif
            #if os(macOS)
            // Bottom left, beside the 18-column table's f-block, where nothing else is drawn. The left-step
            // table is the other way up: its f-block is there, and its empty corner is the top left.
            let legendAtTop = model.layoutKind == .janet
            if !legendAtTop { Spacer() }
            HStack {
                if model.showLegend, let legend = model.legend {
                    Legend(content: legend)
                }
                Spacer()
            }
            .padding(12)
            if legendAtTop { Spacer() }
            #else
            Spacer()
            if model.showLegend, let legend = model.legend, !model.showFillingPath {
                Legend(content: legend)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
            }
            #endif
            if model.showFillingPath {
                FillingPathBar(model: model)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.showFillingPath)
        // These float over the table in a fixed space: past this size they would cover it and run off
        // the screen. The detail view, where the reading happens, grows all the way.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// ⌘1–⌘7 switch layouts, ⌘0 resets the view, and the filling path plays from the keyboard (spec §8).
struct LayoutCommands: Commands {
    let model: TableModel

    var body: some Commands {
        CommandMenu("Layout") {
            ForEach(LayoutKind.allCases) { kind in
                Button(kind.displayName) { model.layoutKind = kind }
                    .keyboardShortcut(KeyEquivalent(kind.shortcutDigit), modifiers: .command)
            }
            Divider()
            Button("Reset View") { model.resetView() }
                .keyboardShortcut("0", modifiers: .command)
            Button("Deselect") { model.selectedNumber = nil }
                .keyboardShortcut(.escape, modifiers: [])
                .disabled(model.selectedNumber == nil)
            Divider()
            Toggle("Show Guides", isOn: Bindable(model).showGuides)
                .keyboardShortcut("g", modifiers: [.command, .shift])
            Toggle("Show Legend", isOn: Bindable(model).showLegend)
                .keyboardShortcut("l", modifiers: [.command, .shift])
        }
        CommandMenu("Color") {
            Picker("Color By", selection: Bindable(model).coloring) {
                ForEach(Array(TileColoring.allCases.enumerated()), id: \.element) { index, coloring in
                    Text(coloring.displayName).tag(coloring)
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                }
            }
            .pickerStyle(.inline)
        }
        // Space plays and pauses, ← and → step (spec §8).
        CommandMenu("Filling Path") {
            Toggle("Show Filling Path", isOn: Bindable(model).showFillingPath)
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button(model.isPlaying ? "Pause" : "Play") { model.togglePlaying() }
                .keyboardShortcut(.space, modifiers: [])
            Button("Step Back") { model.stepFillingPath(by: -1) }
                .keyboardShortcut(.leftArrow, modifiers: [])
            Button("Step Forward") { model.stepFillingPath(by: 1) }
                .keyboardShortcut(.rightArrow, modifiers: [])
            Picker("Speed", selection: Bindable(model).playbackSpeed) {
                ForEach(FillingPlayback.speeds, id: \.self) { speed in
                    Text(FillingPathBar.speedText(speed)).tag(speed)
                }
            }
        }
    }
}
