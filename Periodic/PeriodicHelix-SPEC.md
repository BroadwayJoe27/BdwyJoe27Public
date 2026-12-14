# Periodic Helix — Implementation Spec

A rotatable 3D periodic table for macOS and iOS. The main layout is a helix where each period makes one full turn and each group forms a vertical line. The app can animate between this helix and familiar flat layouts.

> **For Claude Code:** work through the milestones in order. Stop after each one, build it, run the tests and summarize before going on. Check every RealityKit API named here against the installed SDK before using it. Where an API differs or isn't available, use the nearest supported equivalent and note the change in `NOTES.md`.

---

## 1. Goals and non-goals

**Goals**
- Show all 118 elements correctly. Each element appears once, with current IUPAC names (e.g. Ds, Fl, Og, never "Uun/Uuq/Uuo").
- Let the user rotate, zoom and tap elements on both Mac and iPhone.
- Support several layouts with smooth animated transitions between them.
- Color elements by category, by block, or by a numeric property.
- Teach something: periodic trends should be visible in 3D.

**Non-goals (for v1)**
- Isotope data, electron-orbital visualizations, AR placement
- Networking of any kind. The app works fully offline.
- A visionOS target. Keep the code portable, but don't add the target yet.

---

## 2. Platform and stack

| Item | Choice |
|---|---|
| Project | One multiplatform SwiftUI app target (iOS + macOS) |
| Minimum OS | iOS 18, macOS 15 (needed for `RealityView` on these platforms) |
| 3D | RealityKit through `RealityView`. **Do not use SceneKit** (Apple deprecated it in 2025). |
| Language | Swift 6, strict concurrency on |
| Dependencies | None. Use Apple frameworks only. |
| Tests | Swift Testing (`@Test`) for the model and layout code |

---

## 3. Architecture

```
PeriodicHelix/
  App/            PeriodicHelixApp.swift, ContentView.swift
  Model/          Element.swift, ElementStore.swift, Block.swift, Category.swift
  Layout/         Layout.swift (protocol), HelixLayout.swift, FlatTableLayout.swift,
                  LongFormLayout.swift, JanetLayout.swift, ColumnMapping.swift
  Rendering/      TableScene.swift, ElementEntityFactory.swift, ColorScheme.swift
  UI/             ElementDetailView.swift, ControlsView.swift, Legend.swift
  Resources/      elements.json, ATTRIBUTION.md
Tests/
  ElementStoreTests.swift, ColumnMappingTests.swift, LayoutTests.swift
```

**Rule:** files in `Layout/` are pure functions with no RealityKit or SwiftUI imports, so they can be tested without a UI.

```swift
protocol TableLayout {
    var id: String { get }
    var displayName: String { get }
    func position(for element: Element) -> SIMD3<Float>
    func orientation(for element: Element) -> simd_quatf   // tile facing
}
```

---

## 4. Data

- Bundle `elements.json` containing all 118 elements. A suitable source is Bowserinator's *Periodic-Table-JSON* on GitHub. **Check its license and record attribution in `Resources/ATTRIBUTION.md`.** If the license is unsuitable, write the JSON from IUPAC data yourself.
- Fields to keep: `number, symbol, name, atomicMass, period, group (1–18 or nil for f-block), block (s/p/d/f), category, electronegativityPauling?, atomicRadiusPm?, meltingPointK?, densityGcm3?, electronConfiguration, discoveryYear?`.
- Check the data at load time. **Fail loudly in debug builds** if any of these is wrong:
  - There are exactly 118 elements, numbered 1–118 with no gaps.
  - Every symbol is unique.
  - Each period has the right number of elements: 2, 8, 8, 18, 18, 32, 32.

---

## 5. Column mapping (the core logic)

Every element gets a column `c` in the **32-column long-form** table, numbered 0–31:

| Block | Columns | Notes |
|---|---|---|
| s | 0–1 | |
| f | 2–15 | periods 6–7 only |
| d | 16–25 | column 16 = group 3 |
| p | 26–31 | column 31 = noble gases |

Special cases:
- **H** goes in column 0. **He** goes in column 31, above the noble gases.
- **Group 3 is contested.** Make the composition a setting, `Group3Convention`:
  - `.luLr` (default, following the 2021 IUPAC provisional recommendation): La–Yb and Ac–No are in the f-block (columns 2–15). Lu and Lr go in column 16.
  - `.laAc`: La and Ac go in column 16. Ce–Lu and Th–Lr are in the f-block.
  - Show the current convention in the legend so users know the choice was made deliberately.
- `ColumnMapping` must be exhaustively tested. Every element should land in exactly one (period, column) cell, and no cell should hold two elements.

---

## 6. Layouts

### 6.1 Helix (default)
- Each period is one full turn. Angle `θ = 2π · c / 32`.
- Height rises continuously: `y = (period − 1 + c/32) · pitch`, so the helix has no jumps between periods.
- Position: `(R·cos θ, y, R·sin θ)`.
- Each tile lies tangent to the cylinder and faces outward.
- Choose `R` so that one slot, `2πR/32`, is about 1.1× the tile width. Choose `pitch` to be about 1.3× the tile height.
- **Result:** every member of a group is at the same angle, so groups form vertical lines up the cylinder. Empty columns (f-block in periods 1–5, d-block in periods 1–3) appear as gaps, which is correct and worth seeing.

### 6.2 Flat 18-column table
The standard table, with the f-block as a separate block of two rows underneath. Laid out in the XY plane.

### 6.3 Flat 32-column long form
The same mapping as the helix, unrolled into a flat sheet. **This layout makes the helix's logic clear:** the helix is this sheet wrapped around a cylinder.

### 6.4 Janet left-step (stretch goal)
Rows are grouped by n + ℓ, with the blocks ordered f, d, p, s from left to right. He sits above Be. Add an optional cylinder-wrap mode later.

### 6.5 Transitions
- When the layout changes, animate each entity's transform over about 0.8 s with ease-in-out, using `Entity.move(to:relativeTo:duration:timingFunction:)` or the equivalent.
- Optional: add a small stagger by atomic number (about 3 ms per element) for a "wave" effect.

---

## 7. Rendering

- One parent entity is the table root. Each element is a child entity made of:
  - a rounded tile (a box mesh with a small corner radius) using a simple material, and
  - a label created with `MeshResource.generateText`. The symbol is large; the atomic number is small.
- Cache text meshes per symbol. Generate them once at startup, not again whenever the layout changes.
- Lighting: use a simple image-based light or a directional light plus ambient light. The scene should look good in both light and dark mode.
- Tap targets need `InputTargetComponent` and `CollisionComponent` on each tile.

### Color modes (`ColorScheme`)
- **Category** (alkali metal, noble gas, etc.) — default
- **Block** (s, p, d, f)
- **Property gradient:** electronegativity, atomic radius, melting point or density, using a perceptual sequential palette. Elements with no data appear neutral gray with reduced opacity.
- Show a legend that matches the current mode.

---

## 8. Interaction

| Action | Mac | iPhone |
|---|---|---|
| Orbit | Drag (trackpad or mouse) | One-finger drag |
| Zoom | Pinch or scroll | Pinch |
| Select | Click a tile | Tap a tile |
| Reset view | ⌘0 or double-click | Double-tap |
| Switch layout | ⌘1–⌘4 or toolbar picker | Segmented control |

- Try `realityViewCameraControls(.orbit)` first. If it isn't good enough, write a custom orbit camera: drag changes yaw and pitch, pitch is clamped, and zoom changes distance within set limits.
- Selecting an element highlights it (scale 1.15 plus an emissive edge) and opens the details:
  - **Mac:** an inspector sidebar
  - **iPhone:** a bottom sheet (`.presentationDetents([.medium, .large])`)
- Details show the name, number, mass, electron configuration, block, category, available properties and discovery year.

---

## 9. Performance targets
- 60 fps on iPhone 13 or newer and on any Apple-silicon Mac, with all 118 tiles shown.
- Cold launch to an interactive scene in under 1.5 s.
- At most 1 draw-call batch per material. Share materials across tiles that have the same color.

---

## 10. Tests (required)
1. The store loads 118 unique elements, and each period has the right count.
2. `ColumnMapping` gives every element exactly one cell with no collisions, under both `Group3Convention` values.
3. In the helix layout, all group-1 elements share the same angle (within 1e-4 rad), and the same holds for groups 2, 13–18 and the d-block columns.
4. No two elements are within 0.9 × tile width of each other in any layout.
5. The helix's height increases with atomic number throughout.

---

## 11. Milestones

1. **Data and mapping:** model, JSON, validation, `ColumnMapping`, and tests 1–2. No UI yet.
2. **Layouts:** all four `TableLayout` types and tests 3–5.
3. **Static scene:** a `RealityView` showing the flat 18-column table, running on Mac and the iPhone simulator.
4. **Helix and transitions:** the layout picker and animated morphs.
5. **Interaction:** orbit, zoom, select, the detail views, and reset.
6. **Color modes and legend**
7. **Polish:** dark mode, keyboard shortcuts, app icon placeholder, accessibility (VoiceOver label per element, Dynamic Type in the detail views), performance check.
8. **Stretch:** the Janet layout and a Benfey spiral.

---

## 12. Open decisions (defaults chosen; easy to change)
- App name: "Periodic Helix"
- Default Group 3 convention: Lu/Lr
- He placement in the helix: over the noble gases (Janet-style "He over Be" only in the Janet layout)
- Distribution: personal use via Xcode for now; no App Store work in v1
