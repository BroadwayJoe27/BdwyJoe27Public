# Attribution

`elements.json` is adapted from **Periodic-Table-JSON** by Bowserinator and contributors,
<https://github.com/Bowserinator/Periodic-Table-JSON>, file `PeriodicTableJSON.json` at commit
`a4859536499c2cb7ddf2666d8273e4ec98084d0a`.

The original is licensed under the **Creative Commons Attribution-ShareAlike 3.0 Unported** license
(CC BY-SA 3.0, <https://creativecommons.org/licenses/by-sa/3.0/>). The original authors do not endorse this app.

`elements.json` is distributed under the same CC BY-SA 3.0 license.

## Changes made

- Kept elements 1–118 (dropped the placeholder element 119).
- Kept only these fields, renamed to camelCase: `number`, `symbol`, `name`, `atomicMass`, `period`,
  `group`, `block`, `category`, `electronegativityPauling`, `atomicRadiusPm`, `meltingPointK`,
  `densityGcm3`, `electronConfiguration`, `discoveryYear`.
- `group` is null for f-block elements (La–Yb, Ac–No), following the Lu/Lr Group 3 convention.
- `category`: "diatomic nonmetal" and "polyatomic nonmetal" merged into `reactiveNonmetal`;
  every "unknown, probably …" / "unknown, predicted …" became `unknown`.
- `atomicRadiusPm` is the dataset's *calculated* atomic radius (first value), chosen as the most
  consistent set for showing trends.
- `densityGcm3` is the dataset's `density_g_cm3` (gases converted from g/L).
- `discoveryYear` is null for now; the dataset has no discovery years.
