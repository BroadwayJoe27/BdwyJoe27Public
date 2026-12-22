# Periodic Helix — implementation notes

Decisions and deviations from [the spec](PeriodicHelix-SPEC.md), newest milestone last.

## Building and testing

- `PeriodicHelix.xcodeproj` has one multiplatform app target (`PeriodicHelix`, iOS 18 / macOS 15,
  Swift 6, complete strict concurrency) and one hosted unit-test target (`PeriodicHelixTests`, Swift Testing).
  The project uses folder-synchronized groups: any file added under `PeriodicHelix/` or `Tests/` is picked up.
- The shared `PeriodicHelix` scheme runs the tests. From the command line:

  ```
  xcodebuild test -project PeriodicHelix.xcodeproj -scheme PeriodicHelix -destination 'platform=macOS'
  ```

  (Add `CODE_SIGNING_ALLOWED=NO` to skip signing.)
- Signing uses the same development team as NetHackSokoban; bundle id `Hammon.PeriodicHelix`.
- `prototype/index.html` is the three.js geometry prototype (step 0). It is not part of the app.

## Milestone 1: data and mapping

- **Data source:** Bowserinator's Periodic-Table-JSON (CC BY-SA 3.0), trimmed to the spec's fields.
  Credit and every change made are in `PeriodicHelix/Resources/ATTRIBUTION.md`. The trimmed
  `elements.json` carries the same license.
- **`group`** is nil for the f-block (La–Yb, Ac–No), as the spec says; the dataset gave La and Ac group 3.
  `block` and `group` in the file follow the Lu/Lr convention. `ColumnMapping` gives both for either convention.
- **`atomicRadiusPm`** is the dataset's *calculated* atomic radius. The dataset also has empirical,
  van der Waals, covalent and metallic radii; the calculated set is the most consistent for showing trends.
  32 elements have none (mostly the superheavies).
- **`discoveryYear`** was nil for every element until Milestone 8, which added it (see there).
- **Predicted values:** for some superheavy elements the dataset gives predicted melting points and
  densities (e.g. Nh, Rf). They are kept; consider marking or dropping them before the property
  colour modes (Milestone 7).
- **Categories:** "diatomic" and "polyatomic" nonmetals merge into `reactiveNonmetal`; Mt, Ds, Rg, Nh,
  Mc, Lv, Ts and Og are `unknown`.
- **Validation** (`ElementStore.problems(in:)`) checks the count, numbering, unique symbols, per-period
  counts and that only f-block elements lack a group. `ElementStore.bundled()` throws on bad data and,
  in debug builds, stops at an assertion first.
- **`ColumnMapping`** works from the atomic number alone, so a test cross-checks it against the
  period, block and group in the data file.
- **Tests beyond the spec's 1–2:** current IUPAC names, property ranges, the validation failure paths,
  the expected empty columns, explicit placements for both Group 3 conventions, and the data-file cross-check.

## Milestone 2: Aufbau and layouts

- **Angle direction (deviation):** the spec writes angles as `(R cos θ, y, R sin θ)`. Seen from outside
  the cylinder, that runs columns right to left. Every layout here uses `(R sin θ, y, R cos θ)` instead
  (`Orientation.radial`), so columns read left to right and θ = 0 faces the default camera on +z. This is
  a mirror image of the spec's formula; distances, rays and every test are unaffected. The quantum-number
  direction is likewise `u = (cos φ sin θ, sin φ, cos φ cos θ)`.
- **Centring:** all layouts are centred near the origin so morphs don't jump. The helix is shifted down by
  3.5 rows (`HelixLayout.verticalOffset`); the flat tables put period 1 on top.
- **Test 5 under La/Ac:** the helix height rises with atomic number under Lu/Lr. Under La/Ac it drops
  twice, at Ce and Th, because La and Ac move to column 16, after the f-block. That's inherent to the
  convention; a test pins down that these are the only two drops.
- **Quantum-number ring offsets** (§6.6 leaves them to tuning): s 0°, p 10°, d 18°, f 12°. Other
  defaults: Δr 1.5; latitudes s +50°, p +15°, d −15°, f −45°.
- **Orbital-ring defaults** are the revised §6.7 values: Δρ 1.6, H_d 6, H_f 8, arches span the whole
  gap, profile exponent 0.5.
- **Configuration exceptions:** comparing the data file with idealized filling flags 20 elements: the
  spec's 19 plus Lr (real configuration ends 7s² 7p¹). `Aufbau.isException` will drive the detail view.
- **Tile orientation** is part of the layouts: helix and ribbon tiles face outward, quantum-number tiles
  face along u, main-group ring tiles lie flat facing up with their tops toward the centre.

### Default geometry and closest pairs (tile widths; the spec requires ≥ 0.9)

| Layout | Lu/Lr | La/Ac |
|---|---|---|
| Quantum numbers | 1.500 (Pb–Fl), same for both: the model ignores the convention | |
| Orbital rings | 1.167 (Mn–Fe) | 1.167 (Mn–Fe) |
| Helix (R 5.602, pitch 1.3) | 1.099 (Se–Br) | 1.099 (Se–Br) |
| 32-column table | 1.100 (C–N) | 1.100 (C–N) |
| 18-column table | 1.100 (C–N) | 1.100 (C–N) |

`LayoutTests.reportGeometry` prints this table during the test run (lines starting `REPORT`).

## Milestone 3: static scene

- **APIs checked against the installed SDK** (Xcode 26.6, iOS/macOS 26.5 SDK): `RealityView` with
  `RealityViewCameraContent` (`camera = .virtual`), `MeshResource.generateBox(width:height:depth:cornerRadius:)`,
  `MeshResource.generateText(_:extrusionDepth:font:…)`, `PerspectiveCameraComponent` (with
  `fieldOfViewOrientation`), `DirectionalLight`, `InputTargetComponent`, `CollisionComponent` and
  `realityViewCameraControls(.orbit)` (for Milestone 5) all exist as the spec names them, back to iOS 18 / macOS 15.
- **`ColorScheme.swift` defines `TileColoring`**, not a type called `ColorScheme`, which would clash with
  SwiftUI's `ColorScheme` in every view file.
- **Rendering:** each tile is a rounded box (corner radius 0.08) with an unlit dark symbol and atomic
  number on its face. The tile mesh, all 236 text meshes and one material per colour are made once, at
  startup (`ElementEntityFactory`). Tiles already carry `InputTargetComponent` and `CollisionComponent`.
- **Lighting:** RealityView's default image-based light plus one dim directional key light
  (intensity 400). Brighter lights washed the colours out against the default white background.
- **Camera:** a fixed `PerspectiveCamera` framed on the layout's bounding sphere. It fits the width on
  iPhone (50° horizontal field of view) and the height on the Mac (40° vertical).
- **Mac window** opens at 1200 × 860; macOS restores the last size after that.
- Checked by eye on the Mac and on the iPhone 17 simulator (iOS 26.5). Not yet checked: dark mode (Milestone 8),
  a real iPhone.

## Milestone 4: transitions

- **Morphs are driven frame by frame, not with `Entity.move(to:…)` (allowed "equivalent").** `Morph`
  (pure, in `Layout/`) interpolates each tile from its current pose with cubic ease-in-out over 0.8 s,
  3 ms later per atomic number; `TableScene.update(deltaTime:)` applies it on every `SceneEvents.Update`.
  This gives the stagger without 118 timers, restarts cleanly from the in-between poses if you pick
  another layout mid-morph, and keeps the maths testable (`MorphTests`). The camera morphs alongside
  over 0.9 s. Rotations take the shorter arc. A morph ends exactly on the layout's poses.
- **Picker:** a segmented control in the window toolbar on the Mac, a menu at the top on iPhone. A
  **Layout** menu gives ⌘1–⌘5 (Quantum numbers, Orbital rings, Helix, 32-column, 18-column); the spec's
  ⌘6 waits for the Janet layout (stretch milestone).
- **Camera framing** now accounts for the window's shape: flat tables are fitted by width and height,
  3D layouts by their bounding sphere and the narrower field of view. Resizing the window re-frames.
  (Milestone 5's orbit camera will need to stop resizes from undoing the user's view.)
- **On the Mac the 3D view stays below the toolbar**; on iPhone it runs edge to edge under the menu.
- On a narrow Mac window the segmented picker moves into the toolbar's overflow menu; the Layout
  menu and ⌘1–⌘5 still work.
- Checked on the Mac (Quantum → Helix → Orbital rings → 18-column) and on the iPhone 17 simulator
  (Quantum → 32-column).

## Milestone 5: interaction

- **Orbit and zoom use RealityKit's built-in `.realityViewCameraControls(.orbit)`**, as §8 says to try
  first. It orbits on a drag (Mac and iPhone) and zooms on a pinch (iPhone checked; trackpad pinch on the
  Mac not checked). It moves our own camera entity, so morphs and reset glide on from wherever the user
  has turned the view. `content.cameraTarget = scene.root` makes it pivot around the middle of the table.
- **Scroll-wheel zoom on the Mac is ours.** The built-in controls ignore the wheel, so `ScrollWheelZoom`
  (an `NSEvent` local monitor, active only while the pointer is over the 3D view) moves the camera
  toward or away from the table, between 0.25× and 3× the default distance.
- **Framing now aims at the bounding-box middle**, the same point the orbit pivots on. It used to aim
  at the average tile position, which sat the helix low on iPhone and would have made the first drag jump.
- **Resizes re-frame only if the user hasn't moved the camera.** The scene remembers the pose it last
  set; if the camera is still there (no orbit or zoom), a resize or the inspector opening re-fits the
  table. Otherwise the user's view is left alone. Reset (⌘0, double-click, double-tap) glides back.
- **Tap selection does its own hit test (deviation).** `SpatialTapGesture().targetedToAnyEntity()` was
  swallowed by the orbit controls on iPhone; as a simultaneous gesture it fired but picked the wrong
  tiles (Og → Zr, Xe → O), consistent with testing against a different camera. `TileHitTest` (pure, in
  `Layout/`, tested) casts a ray from our camera through the tap and tests each tile's oriented box,
  honouring the selected tile's 1.15 scale. Checked to the pixel against the drawn image on iPhone. The
  tiles keep `InputTargetComponent` and `CollisionComponent` (§7) though nothing uses them now.
- **Gestures:** double-tap/double-click has priority over a single tap, so a single tap waits ~0.3 s.
  Tapping a selected tile again, or empty space, deselects; Escape (Layout ▸ Deselect) too.
- **Highlight:** the selected tile scales to 1.15 and gets an unlit pink slab behind it (the "emissive
  edge"; one shared entity moved between tiles).
- **Details:** Mac uses `.inspector` (the table re-fits beside it); iPhone a sheet with
  `[.medium, .large]` detents and background interaction up to medium, so you can keep tapping tiles.
  It shows name, number, mass (`[294]` for mass numbers), category, block, period and group under the
  current Group 3 convention, discovery year ("Not recorded" until we add the data), the real and
  idealized configurations with a note when they differ, the added electron's quantum numbers, and
  the four properties ("No data" where missing). Text is built by `ElementDetails` (pure, tested).
- 55 tests pass. Checked on the Mac (click select, inspector, orbit, scroll zoom, ⌘0, double-click,
  Escape) and the iPhone 17 simulator (tap select, sheet, orbit, pinch, double-tap).

## Milestone 6: filling path and guides

- **Filling path:** 117 short cylinders (`MeshResource.generateCylinder`, one shared mesh, unlit pink)
  from each tile to the next, reshaped every frame while tiles morph, so the path rides along with
  the morph. Segments past the current element are hidden. The current element scales to 1.3 (the
  selection's 1.15 otherwise); later elements fade to 15% with `OpacityComponent`.
- **Playback** lives in `FillingPlayback` (pure, tested): 0.25 s per element at 1×, also 0.5× and 2×;
  it stops at Og, and Play from Og starts again at H. Scrubbing or stepping pauses. The model mirrors
  only the current element and play state into observable properties, so SwiftUI isn't redrawn on
  every frame.
- **Caption:** element, "4s → 3d" (in pink) when a new subshell starts or "filling 3d", and the
  idealized configuration. Tests check the path really drops inward at 4s → 3d, 6s → 4f and 7s → 5f
  in the quantum-number model.
- **Controls:** a bar at the bottom while the path is on (play/pause, scrubber, speed, close). Mac:
  toolbar toggles, a **Filling Path** menu (⇧⌘F show, Space play/pause, ←/→ step, speed) and
  **Layout ▸ Show Guides** (⇧⌘G). iPhone: a ••• menu beside the layout menu with both toggles.
- **Guides** (`GuideGeometry`, pure, tested): quantum model, 7 shell spheres at 6% opacity, a ring and
  label per subshell, a ray per (ℓ, k) with group numbers 1–18; orbital rings, 7 period circles and 8
  labelled main-group rays; helix, 32 column lines (unlabelled, as in the prototype). Flat tables have
  none. Guides hide while tiles morph and return when they land. All of a layout's lines are one mesh
  built from `TubeMesh` (`MeshDescriptor`); labels use `BillboardComponent` to face the camera.
- **Translucent guides don't write depth** (`UnlitMaterial.writesDepth = false`): otherwise the shell
  spheres hid every ring and ray inside them.
- **Scene graph change:** tiles now sit under `TableScene.tilesRoot`; guides and the path are its
  siblings. The orbit pivot and scroll-zoom centre use `tilesRoot`, so labels outside the table don't
  shift them.
- Not checked: dragging the scrubber on the Mac (background input can't move a SwiftUI slider);
  Step, Play and Pause from the menu were checked there, and the scrubber on iPhone.
- 64 tests pass.

## Milestone 7: colour modes and legend

- **Six modes:** category (default), block, and four property gradients: electronegativity,
  atomic radius, melting point and density. Picked from the Mac toolbar or the **Color** menu
  (⌥⌘1–6), or from the ••• menu on iPhone.
- **Gradient:** viridis (9 stops, interpolated), chosen because it is perceptually even, readable for
  most colour-blind viewers and in greyscale. Density uses a **log scale**: values run from hydrogen gas
  (0.00009) upward, and a linear scale would paint every gas the same.
- **Missing data:** grey at 40% opacity; the legend counts them ("No data (18)"). This opacity
  multiplies with the filling path's fade, so both can apply at once.
- **Readable labels:** each tile's symbol and number switch between dark and light text, picked by
  WCAG contrast against the tile colour (light on the dark end of viridis).
- **Legend:** swatches for category and block, a gradient bar with its min and max (unit in the title)
  for properties, plus the Group 3 convention in use; the quantum model says its group 3 follows filling
  order. Mac: bottom left, beside the f-block in the flat tables. iPhone: above the bottom edge, two
  columns, hidden while the filling-path bar is showing. Toggle with ⇧⌘L or the ••• menu.
- **Data note:** the dataset gives *predicted* densities for Rf–Rg (up to 40.7 g/cm³ for Hs), so the top
  of the density scale is a prediction, not osmium (22.6). Kept, since the detail view shows the same
  values; easy to exclude if you'd rather.
- Colour logic moved to `Model/Coloring.swift` (pure, tested); `Rendering/ColorScheme.swift` only
  converts to RealityKit colours.
- 72 tests pass.

## Milestone 8, part 1: app icon, first install on a device

- **Icon:** a three-turn helix of rounded tiles for H–Ge, in their category colours, with the pink
  filling path through them, on a dark navy gradient. Drawn by `Tools/render_app_icon.py` (Pillow) from
  `elements.json`; rerun it to change the design. iOS gets one full-bleed 1024 image (the system rounds
  the corners); macOS gets the usual 16–512 @1x/@2x set, a rounded square on the Big Sur grid with a
  shadow. It is a plain asset-catalog icon, not an Icon Composer `.icon`, so it has no Liquid Glass,
  dark or tinted variants.
- **Device install:** Release build signed automatically (team 774G4WJ84P), installed and launched on
  the iPhone 17 with `devicectl`:
  `xcodebuild build … -configuration Release -destination 'id=00008150-001D24142693401C' -allowProvisioningUpdates`,
  then `xcrun devicectl device install app --device <id> PeriodicHelix.app`. With a free development
  team the profile expires after 7 days; with a paid account it lasts a year.

## Milestone 8, part 2: opening view, discovery dates, dark mode, accessibility, performance

- **Opens in the 18-column table** (`TableModel.initialLayout`), at Joe's request; §12 had the
  quantum-number model. The picker order and ⌘1–⌘5 are unchanged.
- **Discovery dates** come from Wikipedia's timeline (pinned revision, see ATTRIBUTION.md). Wikidata was
  tried first but has gaps (Zn, Sn, Sb, Hg, Pb, Bi) and errors (B 1892, Pr 1841). The timeline's rule is
  *first observed*, earlier than many textbooks give (K 1702, Al 1746), so a second field, `isolationYear`,
  is shown when it differs: "Discovered 1702 / Isolated 1807". Elements known by 1500 show "Known since:
  About 5000 BC". "Before 5000 BC" in the source also becomes "About 5000 BC"; Nh's 2003–2004 becomes 2003.
- **Dark mode:** guides have a light and a dark palette (`GuideRenderer.Palette`). At the light-mode opacity the
  seven shells add up to a solid disc on black, so dark uses 1.2% instead of 6%. No-data tiles use a darker
  grey with light text in dark mode.
- **VoiceOver:** RealityKit's `AccessibilityComponent` is ignored in a `RealityView` with a virtual camera
  (checked in the Mac's accessibility tree), so `TileAccessibilityLayer` puts an invisible SwiftUI element
  over each tile: "Iron, F e, element 26", "Transition metal, period 4, group 8", with an action that opens
  the details. Tiles are projected to the screen once each time the view comes to rest, not every frame.
  They read in order of atomic number. The legend now reads its contents, not just its title.
- **Dynamic Type:** the details scale to the largest accessibility size. The controls floating over the table
  stop at xxLarge: beyond that they ran off the screen and hid the ••• menu.
- **Framing:** the orbital models leave room for the group numbers outside the last shell.
- **Shortcuts:** all of §8 is covered except ⌘6, which waits for the Janet layout (M9).
- **Performance** (`PerformanceProbe`, run with the `-perf` launch argument; Release builds):
  - Mac: 150–163 fps in every layout, morph and colour mode (target 60). 99th-percentile frame 20 ms or less.
    The longest single frame was 62 ms, around the first morph into the quantum-number model.
  - Mac launch to first frame: 1.70 s on the very first run of a new build, 0.59 s after that (target 1.5 s).
  - iPhone 17, three runs: 60 fps at rest in the 18-column and quantum-number views, 59–60 fps through
    morphs, 58–60 fps with the filling path playing at 2×. Launch to first frame 0.43–0.46 s (0.65 s on the
    first run of a new build).
  - The first morph to the quantum-number model used to have an 81 ms frame, from building the guides as the
    tiles landed. `TableScene.prepareGuidesWhenStill` now builds them one layout at a time just after launch (and
    after a light/dark switch), while nothing is moving; that morph's worst frame is now 25–33 ms. The cost
    moved to one frame of 50–66 ms in the first two seconds, when the picture is normally still.
  - The spec's floor is an iPhone 13, which hasn't been tested.
- Not checked: a listen-through with VoiceOver itself, only the accessibility tree and its actions on the Mac.
- 76 tests pass.

## Milestone 9: Janet left-step table and Benfey spiral

- **Left-step (⌘6, `JanetLayout`):** a row per n + ℓ, blocks f, d, p, s, read straight from each element's added
  electron, so the Group 3 convention doesn't apply (the legend says so) and atomic number always increases
  along each row. Guides show the block letters and n + ℓ. The optional cylinder wrap isn't built.
- **Spiral (⌘7, `BenfeyLayout`):** the spec's §6 doesn't describe it, so this is our own geometry after Benfey's
  design, not a tracing: H at the centre, main groups as rays, d- and f-blocks on two peninsulas. It follows
  the Group 3 convention. The guide is the spiral line itself plus group numbers.
- **Spiral spacing:** turns are 1.31 tile widths apart. Below about 1.305, turned tiles overlap at the
  peninsulas' tips (Pu–Am), even though the spec's centre-distance test passes, so there is a stricter
  test for overlapping squares. Each tile is square to the line but never more than 45° from upright.
- **Mac legend** moves to the top left in the left-step table, whose f-block is at the bottom left.
- Not done: performance wasn't measured again, and the new layouts weren't looked at in dark mode.
- 79 tests pass.

## Element details, second version

Asked for after Milestone 9; replaces the panel from Milestone 5 and most of the data from Milestones 1 and 8.

- **Panel:** always visible at the top: symbol, name, number, block, period, group, molar mass, shorthand
  configuration, phase and category. Then electrons, a Properties section that opens (and stays as you left it),
  and history and occurrence. Selecting a row shows its note and source. Properties is a button, not a
  `DisclosureGroup`, whose only click target on the Mac is its small triangle.
- **Data:** `Tools/build_element_data.py` builds `elements.json` from ten downloads. Each value carries a kind
  (measured, estimated, predicted, not measured, no value, not applicable), a source and sometimes a note.
  Predictions are italic with a dashed tag. The old data showed predictions such as hassium's density as if measured.
- **"Predicted"** covers elements 100 and up: none has been made in visible amounts, so no bulk property can have
  been measured. Below that, extrapolated values are "estimated". Configurations are "predicted" from 104 up.
- **Phase** is at 25 °C, not "room temperature", which has no fixed value (it matters for Cs and Ga).
- **Radii:** covalent (Cordero, then Pyykkö) and van der Waals, each labelled. Radius colouring now uses covalent
  radii; it used calculated atomic radii before.
- **Colouring** by a property leaves predicted values grey, so they can't stretch the scale.
- **Valence electrons** has no single definition for the d- and f-blocks. Ours: electrons outside the noble-gas core,
  less a filled f subshell once a d or p subshell is in use, and a filled d subshell once a p subshell is
  (Zn 12, Hf 4, Pb 4). The row's note says so.
- **Filling-order exceptions** have a corner mark in the left-step and quantum-number layouts only, explained in the
  legend and read out by VoiceOver. All configurations match NIST for the 108 elements it covers.
- **Longest-lived isotope:** NUBASE entries resting on one or two decays are skipped (Mt-277, Ds-282, Cn-286, Fl-290, Og-295).
- **Sources that disagree** (used, then the other):
  - Electronegativity, PubChem over CRC, as before: Tc 1.9/2.1, Lu 1.27/1.0, W 2.36/1.7, Au 2.54/2.4, Hg 2.0/1.9,
    Tl 1.62/1.8, Pb 2.33/1.8, Bi 2.02/1.9, U 1.38/1.7.
  - Ionization energy (eV), NIST over PubChem: Tc 7.12/7.28, Ta 7.55/7.89, Os 8.44/8.7, Fr 4.07/3.9, Ac 5.38/5.17, Th 6.31/6.08.
  - Boiling point (K), against PubChem: Ra 2010/1413, Np 4447/4175, Am 2880/2284. Melting point: Bk 1259/1323.
  - Density (g/cm³), against PubChem: At 8.93/7, Am 12.0/13.69, Bk 14.78/14.
- Checked on the Mac (light) and the iPhone 17 simulator (dark, normal and largest text). Performance wasn't
  measured again.
- 84 tests pass.
