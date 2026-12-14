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

/// Controls laid over the 3D view on iPhone. On the Mac they live in the window toolbar instead.
struct ControlsView: View {
    let model: TableModel

    var body: some View {
        #if os(iOS)
        VStack {
            LayoutPicker(model: model)
                .padding(.horizontal, 8)
                .background(.regularMaterial, in: Capsule())
                .padding(.top, 8)
            Spacer()
        }
        #endif
    }
}

/// ⌘1–⌘5 switch layouts and ⌘0 resets the view (spec §8), on the Mac and on iPad with a keyboard.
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
        }
    }
}
