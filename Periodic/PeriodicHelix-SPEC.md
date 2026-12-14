# Periodic Helix — Implementation Spec

A rotatable 3D periodic table for macOS and iOS that arranges the elements by their orbitals. **The main view is the quantum-number model (§6.6):** each element is placed by the quantum numbers of the electron it adds compared with the element before it. There is also an **orbital-ring model (§6.7)** in which the d-block and f-block rise out of the main plane as ribbons. The app can animate smoothly between these, a helix, and the familiar flat tables, and can play back the order in which electron subshells fill.

> **For Claude Code:** work through the milestones in order. Stop after each one, build it, run the tests and summarize before going on. Check every RealityKit API named here against the installed SDK before using it. Where an API differs or isn't available, use the nearest supported equivalent and note the change in `NOTES.md`.

---

## 1. Goals and non-goals

**Goals**
- Show all 118 elements correctly. Each element appears once, with current IUPAC names (e.g. Ds, Fl, Og, never "Uun/Uuq/Uuo").
- Let the user rotate, zoom and tap elements on both Mac and iPhone.
- Support several layouts with smooth animated transitions between them.
- Color elements by category, by block, or by a numeric property.
- Teach something: periodic trends should be visible in 3D, and so should *why* the table has its shape (the order in which subshells fill).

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
                  LongFormLayout.swift, JanetLayout.swift, ColumnMapping.swift,
                  Aufbau.swift, QuantumNumberLayout.swift, OrbitalRingLayout.swift,
                  ArcSampler.swift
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

### 6.6 Quantum-number model (default view)

**Step 1: find each element's added electron (`Aufbau.swift`).**
Fill subshells in the idealized Madelung (n + ℓ, then n) order:

`1s 2s 2p 3s 3p 4s 3d 4p 5s 4d 5p 6s 4f 5d 6p 7s 5f 6d 7p`

A subshell with angular-momentum number ℓ holds `cap = 2(2ℓ+1)` electrons (s 2, p 6, d 10, f 14). Walking Z = 1…118 through this order gives every element:
- `n`, `ℓ`
- `k` = how far into the subshell the new electron is, from 0 to cap − 1

Convert `k` to quantum numbers using Hund's rule (each orbital gets one electron before any orbital gets two). Let `half = 2ℓ + 1`:
- if `k < half`: `m_s = +½`, `m_ℓ = ℓ − k`
- otherwise: `m_s = −½`, `m_ℓ = ℓ − (k − half)`

Things to document in the UI's "About this model" text:
- Ordering m_ℓ from +ℓ down to −ℓ is a **convention**, not physics.
- These are **idealized** configurations. About 20 elements have different real ground-state configurations (e.g. Cr, Cu, Nb, Mo, Ru, Rh, Pd, Ag, Pt, Au, La, Ce, Gd, Ac, Th, Pa, U, Np, Cm). Place elements by the idealized configuration. The detail panel shows both the idealized and the real configuration (the real one comes from the data file), and marks the exceptions.
- Strict Madelung order puts La–Yb in 4f and Lu in 5d, which **matches the Lu/Lr Group 3 convention**. This model ignores the `Group3Convention` setting. The legend says so.
- **He ends up with Be/Mg (group 2)** because its added electron is 1s, k = 1. Treat this as a feature: it's the same placement as the Janet table. He keeps its noble-gas color.

**Step 2: geometry.** An element's direction depends only on (ℓ, k), and its distance from the center depends only on n:

```
position = r(n) · u(ℓ, k)
r(n)     = n · Δr                      Δr ≈ 1.5 × tile width
u(ℓ, k)  = (cos φℓ · cos θ, sin φℓ, cos φℓ · sin θ)
θ        = 2π · (k + 0.5) / cap(ℓ) + offset(ℓ)
φ        = latitude per ℓ: s +50°, p +15°, d −15°, f −45°
offset   = per-ℓ constants, tuned so the rings don't stack directly above each other
```

What this produces:
- **Each shell n is a sphere.** Each subshell is a ring at its own latitude on that sphere.
- **On every ring, spin-up and spin-down electrons fill opposite halves.**
- **Every group is a ray from the center.** Its members share (ℓ, k) and differ only in n. Example: Li, Na, K, Rb, Cs and Fr all lie on one line outward.
- **3d sits on shell 3,** inside the 4s and 4p elements of the same period. That's exactly why period 4 is "late," and the filling-path animation (§6.8) makes it obvious.

Put all constants (Δr, latitudes, offsets) in one `QuantumNumberLayout.Parameters` struct. Defaults must pass the collision test (§10).

Tile orientation: face outward along `u`.

### 6.7 Orbital-ring model (the source image's design, done correctly)

- **Rings by period.** Period p is a ring of radius `ρ(p) = p · Δρ` (Δρ ≈ 1.6 × tile width) in the y = 0 plane.
- **Main-group sectors.** s and p elements sit at eight angles. Main-group index j: s columns → 0–1, p columns → 2–7. He is j = 7. Angle `θ = 2π · j / 8`. Groups 1, 2 and 13–18 form rays from the center. Tiles lie flat, facing +y.
- **Ribbon shape.** Each ribbon lies on the cylinder of radius ρ(p) and spans the **whole** gap between j = 1 and j = 2, from θ1 = θ(j = 1) to θ2 = θ(j = 2). For t from 0 to 1:
  - `θ(t) = θ1 + (θ2 − θ1) · t`
  - `y(t) = ±H · sin(πt)^a`, with the profile exponent **a = 0.5** (a flattened, rounded top)
- **d ribbon (periods 4–7).** Arches **upward**: `y(t) = +H_d · sin(πt)^a`, H_d = 6 tile widths.
- **f ribbon (periods 6–7).** Arches **downward**: `y(t) = −H_f · sin(πt)^a`, H_f = 8 tile widths. The two ribbons share the same angles, but one is above the plane and one below, so they never meet.
- **Going around any period's ring therefore traces the order of the 32-column table:** s, then f (dips below the plane across the gap), then d (rises above it across the same gap), then p.
- **Space tiles evenly along the arc's length, not evenly in t.** Equal steps in t crowd tiles together at the top of each arch. `ArcSampler` should measure the curve numerically and place a ribbon's N tiles at arc lengths `L · (i + 1) / (N + 1)` for i = 0…N − 1. That leaves one spacing free at each end, so the ribbon clears the flat main-group tiles at j = 1 and j = 2.
- **Why not a narrower or sharper arch.** An earlier version gave each ribbon half the gap and a plain sine profile (a = 1). It cannot pass the collision test at any height: the arch is so much taller than it is wide that its top becomes a hairpin, and the two tiles at the top end up side by side, too close together (Mn–Fe at 0.62 tile widths with H_d = 6, worse when lower). A geometry prototype measured these closest pairs with the defaults above (Δρ = 1.6):

  | Arch width | a | H_d / H_f | Closest pair |
  |---|---|---|---|
  | half gap | 1 | 6 / 8 | 0.62 (Mn–Fe), fails |
  | half gap | 0.35 | 6 / 8 | 0.89 (Mn–Fe), fails |
  | whole gap | 1 | 6 / 8 | 1.01 (Mn–Fe) |
  | **whole gap** | **0.5** | **6 / 8** | **1.17 (Mn–Fe), default** |
  | whole gap | 0.25 | 6 / 8 | 0.61 (La–Ce), fails: the top is too flat |

- Put Δρ, H_d, H_f, the arch width (as a share of the gap, default 1) and a in one `OrbitalRingLayout.Parameters` struct. Defaults must pass the collision test (§10).
- Ribbon tiles face outward along the radius. This model respects `Group3Convention` because it uses `ColumnMapping`.

### 6.8 Filling-path animation
- Draw a thin tube through the element positions in order of atomic number, for whichever layout is current. Build it from short cylinder segments, or as one swept mesh if that's practical.
- **Controls:** play/pause and a scrubber for Z from 1 to 118. The current element is highlighted.
- **Caption:** the subshell being filled (e.g. "4s → 3d") and the element's idealized electron configuration.
- **In the quantum-number model, the path visibly drops back toward the center** when 3d starts after 4s, and again for 4f and 5d. That is the main thing this view teaches.
- Speeds: 0.5×, 1× (about 0.25 s per element), 2×.

### 6.9 Visual guides (toggleable)
- Translucent spheres for each shell (alpha about 0.06) in the quantum-number model.
- Faint ring guides for each subshell, labeled "3d", "4f", etc.
- Faint lines along the group rays (both orbital models), labeled with group numbers.

### 6.10 Transitions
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
| Switch layout | ⌘1–⌘6 or toolbar picker | Menu picker |
| Filling path | Space to play/pause, ←/→ to step | Play button + scrubber |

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
6. **Aufbau:** the subshell element counts add up to 118. Spot checks: H = (1, 0, k 0); Fe = (3, 2, k 5, m_ℓ +2, m_s −½); La = (4, 3, k 0); Lu = (5, 2, k 0); Og = (7, 1, k 5).
7. **Quantum-number model, groups:** in each of groups 1, 2 and 3–18, all members have the same direction `u` (within 1e-5) and their `r` increases with n. He has the same direction as group 2.
8. **Quantum-number model, uniqueness:** no two elements share the same (n, ℓ, k).
9. **Orbital-ring model:** tiles along each arc are evenly spaced by arc length (within 5%). Run test 4 (no collisions) on both orbital models with their default parameters.

---

## 11. Milestones

1. **Data and mapping:** model, JSON, validation, `ColumnMapping`, and tests 1–2. No UI yet.
2. **Aufbau and layouts:** `Aufbau`, the quantum-number model, the orbital-ring model (with `ArcSampler`), the flat tables and the helix, plus tests 3–9. No UI yet. **Stop here and report the default geometry parameters and the closest distance between any two tiles in each layout.**
3. **Static scene:** a `RealityView` showing the quantum-number model, running on Mac and the iPhone simulator.
4. **Transitions:** the layout picker and animated morphs between all layouts.
5. **Interaction:** orbit, zoom, select, the detail views (with idealized vs. real configuration), and reset.
6. **Filling-path animation and visual guides** (§6.8–6.9)
7. **Color modes and legend**
8. **Polish:** dark mode, keyboard shortcuts, app icon placeholder, accessibility (VoiceOver label per element, Dynamic Type in the detail views), performance check.
9. **Stretch:** the Janet layout and a Benfey spiral.

---

## 12. Open decisions (defaults chosen; easy to change)
- App name: "Periodic Helix" (could become "Orbital Table" now that the orbital models are the main view)
- Default layout: quantum-number model
- m_ℓ filling order: +ℓ → −ℓ (spin-up electrons first)
- Default Group 3 convention: Lu/Lr (affects the flat tables, the helix and the orbital-ring model)
- He placement in the helix: over the noble gases (Janet-style "He over Be" only in the Janet layout)
- Distribution: personal use via Xcode for now; no App Store work in v1
