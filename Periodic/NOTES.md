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
- **`discoveryYear`** is nil for every element: the dataset only names discoverers. Fill it from a
  sourced list before Milestone 5 shows it in the detail view.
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
