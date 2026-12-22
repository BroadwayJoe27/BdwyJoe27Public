# Attribution

`elements.json` is built by `Tools/build_element_data.py` from the sources below, all downloaded on
22 December 2026. Each value names its source by a key into `sources.json`, and the app shows it when a row is
selected. None of the original authors endorses this app.

`elements.json` is distributed under the **Creative Commons Attribution-ShareAlike 4.0 International** license
(CC BY-SA 4.0, <https://creativecommons.org/licenses/by-sa/4.0/>), because parts of it are adapted from
CC BY-SA material.

| Data | Source | License |
|---|---|---|
| Symbol, name, period, group, block, category, configuration | Periodic-Table-JSON by Bowserinator and contributors, <https://github.com/Bowserinator/Periodic-Table-JSON>, commit `a4859536499c2cb7ddf2666d8273e4ec98084d0a` | CC BY-SA 3.0 |
| Atomic weights | IUPAC CIAAW abridged table, <https://www.ciaaw.org/abridged-atomic-weights.htm>, checked against NIST | facts, cited |
| Isotopes, half-lives, occurrence | NUBASE2020, Kondev et al., *Chinese Physics C* 45, 030001 (2021) | facts, cited |
| Covalent and van der Waals radii, ionization energies (NIST ASD), most phase-change points and densities (CRC), oxidation states | mendeleev by Lukasz Mentel, <https://github.com/lmmentel/mendeleev>, commit `b30426e51267179861f217ef02e46605250718aa`; original papers in `sources.json` | MIT |
| Electronegativity, some gaps elsewhere | PubChem periodic table, <https://pubchem.ncbi.nlm.nih.gov/periodic-table/> | U.S. public domain |
| Electron affinities | Wikipedia, "Electron affinity (data page)", revision 1382065069 | CC BY-SA 4.0 |
| Discovery and isolation years and people | Wikipedia, "Timeline of chemical element discoveries", revision 1390171005 | CC BY-SA 4.0 |
| Name origins (`Tools/name_origins.json`) | Reworded from Wikipedia, "List of chemical element name etymologies", revision 1384916044 | CC BY-SA 4.0 |
| Values and predictions for the rarer elements | Wikipedia, the elements' infobox templates | CC BY-SA 4.0 |

## Changes made to Periodic-Table-JSON

- Kept elements 1–118 and only the fields listed above.
- `group` is null for f-block elements (La–Yb, Ac–No), following the Lu/Lr Group 3 convention.
- "Diatomic nonmetal" and "polyatomic nonmetal" merged into `reactiveNonmetal`; every "unknown, probably …" and
  "unknown, predicted …" became `unknown`.

## SHA-256 of the main downloads

- mendeleev `elements.db`: `8a6312b57603e22c58ab28005bb8cacfbff721bc859eea8ddc2b784c17ffd717`
- PubChem CSV: `8180771620bba1dcef912a54b081f244aaa33d37949242ebd6442d34362ba1e9`
- NUBASE2020: `1585a5eea86c5e17e90307c7e6e786d060049c4039e392a261ff6db977df9859`
- CIAAW page: `f9e9554471749c55a624aec55151922470a7f4104c62811eb194fed9731b907d`
- NIST weights: `0c6d8ccf961c71258a9eaaa10d5c99213cb517e1c2006ec4ccc027e213038afc`
