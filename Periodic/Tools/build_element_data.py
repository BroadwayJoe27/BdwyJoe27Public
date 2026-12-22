"""Builds elements.json from the sources listed in Resources/sources.json.

Usage: python3 -I Tools/build_element_data.py SOURCE_DIR PeriodicHelix/Resources/elements.json

SOURCE_DIR holds the raw downloads (see ATTRIBUTION.md): weights.html, nist.txt, nubase.txt, elements.db,
pubchem.csv, infobox.json, timeline.wiki, ea.wiki, old_electronegativity.json. The existing elements.json supplies the number, symbol, name,
period, group, block, category and electron configuration, which this script never changes.

Every value is stored as {"value", "kind", "source", "note"}. `kind` is left out for a measured value; otherwise
"estimated" or, from fermium on, "predicted" (calculated or extrapolated), "notMeasured" (never measured), "noValue" (none of our
sources has one) or "notApplicable" (the property does not exist for this element; the note says why).
Prints every disagreement between sources worth a look.
"""
import csv
import html
import json
import os
import re
import sqlite3
import sys

KJ_PER_EV = 96.4853
SPELLINGS = {"Caesium": "Cesium", "Aluminium": "Aluminum", "Sulphur": "Sulfur"}
# NUBASE2020 half-lives for these rest on one or two decay events; skip them when choosing the longest-lived.
UNCONFIRMED = {(109, 277), (110, 282), (112, 286), (114, 290), (118, 295)}
# Later mentions the timeline abbreviates without a link.
INITIALS = {"A. Ghiorso": "Albert Ghiorso", "G. T. Seaborg": "Glenn T. Seaborg", "R. A. James": "Ralph A. James",
            "S. G. Thompson": "Stanley G. Thompson", "G. Münzenberg": "Gottfried Münzenberg", "E.M. McMillan": "Edwin McMillan",
            "P.E.L. de Boisbaudran": "Paul Emile Lecoq de Boisbaudran", "P. E. L. de Boisbaudran": "Paul Emile Lecoq de Boisbaudran",
            "J. C. G. de Marignac": "Jean Charles Galissard de Marignac", "S. L Hermann": "Karl Samuel Leberecht Hermann",
            "G. Gahn": "Johann Gottlieb Gahn", "C. Löwig": "Carl Jacob Löwig", "K. Morita": "Kosuke Morita"}
# Cells the timeline merges with the row above.
SHARED_ISOLATORS = {19: "Humphry Davy", 65: "Wilhelm Klemm and H. Bommer", 77: "Smithson Tennant"}
UNCERTAIN = r"predict|estim|extrap|calc|\?"


# MARK: Wikitext

def strip(text):
    text = re.sub(r"<!--.*?-->|<ref[^>]*/>", "", text, flags=re.S)
    text = re.sub(r"<ref.*?</ref>", "", text, flags=re.S)
    for _ in range(4):
        text = re.sub(r"\{\{[^{}]*\}\}", "", text)
    text = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", text)
    text = html.unescape(re.sub(r"<[^>]*>", "", text)).replace("\xa0", " ").replace("'''", "").replace("''", "")
    return re.sub(r"\s+", " ", text).strip()


def infobox_fields(text):
    text = re.sub(r"\{\{(?:nowrap|val)\|([^{}|]*)[^{}]*\}\}", r"\1", text)
    text = re.sub(r"<!--.*?-->|<ref[^>]*/>", "", text, flags=re.S)
    text = re.sub(r"<ref.*?</ref>", "", text, flags=re.S)
    return {m[1]: strip(m[2]) for m in re.finditer(r"^\|\s*([^=|\n]+?)\s*=(.*?)(?=^\||^\}\})", text, flags=re.S | re.M)}


def number(text):
    """The number in "283 ± 11", "beta: 1259" or "23–24" (the middle of a range), and the range if it is one."""
    text = re.sub(r"\(\d+\)", "", text.split(":")[-1]).split("±")[0].strip().lstrip("~≈")
    parts = [float(p) for p in re.findall(r"\d+(?:\.\d+)?", text)]
    if not parts:
        return None, None
    if len(parts) == 2 and "–" in text:
        return round(sum(parts) / 2, 3), text
    return parts[0], None


# MARK: Discovery

def year(text):
    match = re.search(r"\d{3,5}", text)
    if not match:
        return None
    return -int(match.group()) if re.match(r"[^\d]*\d+ BC", text) else int(match.group())


def unlink(cell):
    """A cell's text with templates left in: some years are written {{circa|1500}}."""
    return re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", cell).strip()


def people(cell, full_names):
    """Names as the timeline gives them, with initials written out where it links to the person's page."""
    cell = re.sub(r"<ref[^>]*/>", "", cell)
    cell = re.sub(r"<ref.*?</ref>", "", cell, flags=re.S)

    def expand(match):
        target, label = match[1], match[2] or match[1]
        return re.sub(r" \([^)]*\)$", "", target) if re.search(r"\b[A-Z]\.", label) else label
    text = strip(re.sub(r"\[\[([^\]|]*)(?:\|([^\]]*))?\]\]", expand, cell).replace("&nbsp;", " "))
    for short, full in sorted((full_names | INITIALS).items(), key=lambda pair: -len(pair[0])):
        if full not in text:
            text = re.sub(r"(?<![A-Z]\. )(?<![\w.])" + re.escape(short) + r"(?!\w)", full, text)
    return text.replace(" and, ", " and ") or None


def discoveries(text):
    text = text.replace("&nbsp;", " ")
    full_names = {}
    for target, label in re.findall(r"\[\[([^\]|]*)\|([^\]]*)\]\]", text):
        if re.fullmatch(r"(?:[A-Z]\. ?|[A-Z]\.-[A-Z]\. ?)+[\w’'-]+", label):
            full_names[label] = re.sub(r" \([^)]*\)$", "", target)
    plain = re.sub(r"<ref[^>]*/>", "", text)
    plain = re.sub(r"<ref.*?</ref>", "", plain, flags=re.S)
    ancient, modern = plain.split("==Modern discoveries==")
    found = {}
    for section, is_modern in ((ancient, False), (modern, True)):
        for row in re.split(r"^\|-.*$", section, flags=re.M):
            # A bar inside [[...|...]] is not a cell break; only a leading or doubled one is.
            cells = [re.sub(r"^\s*(?:data-sort-value|rowspan|colspan|style)=[^|\[]*\|", "", c)
                     for c in re.split(r"^\||\|\|", row, flags=re.M)[1:]]
            if len(cells) < 4 or not re.fullmatch(r"\d{1,3}", strip(cells[0])):
                continue
            entry = {"name": strip(cells[1]), "year": year(unlink(cells[2])), "isolated": None, "by": None, "isolatedBy": None}
            if is_modern:
                entry["by"] = people(cells[3], full_names)
                entry["isolated"] = year(unlink(cells[4])) if len(cells) > 4 else None
                if entry["isolated"] and len(cells) > 6:   # the last cell is the notes
                    entry["isolatedBy"] = people(cells[5], full_names)
                elif entry["isolated"]:
                    entry["isolatedBy"] = SHARED_ISOLATORS[int(strip(cells[0]))]
            elif len(cells) > 4:
                entry["by"] = strip(cells[4]) or None
            found[int(strip(cells[0]))] = entry
    return found


# MARK: Isotopes

SECONDS = {"ys": 1e-24, "zs": 1e-21, "as": 1e-18, "fs": 1e-15, "ps": 1e-12, "ns": 1e-9, "us": 1e-6, "ms": 1e-3,
           "s": 1, "m": 60, "h": 3600, "d": 86400}
YEAR = 31556926
SECONDS |= {p + "y": YEAR * 10 ** (3 * i) for i, p in enumerate(["", "k", "M", "G", "T", "P", "E", "Z", "Y"])}


def trimmed(value):
    text = f"{value:,.6g}" if value < 1e6 else str(value)
    return re.sub(r"\.0+$", "", text)


def half_life_text(value, unit):
    seconds = value * SECONDS[unit]
    years = seconds / YEAR
    if unit.endswith("y") and unit != "y" or (unit == "y" and years >= 1000):
        for size, word in ((1e9, "billion"), (1e6, "million")):
            if size <= years < size * 1000:
                return f"{trimmed(years / size)} {word} years"
        if years < 1e6:
            return f"{trimmed(round(years))} years"
        power = len(str(int(years))) - 1
        return f"{trimmed(years / 10 ** power)} × 10{str(power).translate(str.maketrans('0123456789', '⁰¹²³⁴⁵⁶⁷⁸⁹'))} years"
    word = {"y": "years", "d": "days", "h": "hours", "m": "minutes", "s": "seconds", "ms": "milliseconds"}[unit]
    return f"{trimmed(value)} {word}"


def isotopes(path):
    rows = {}
    for line in open(path, encoding="latin1"):
        if line.startswith("#") or line[7] != "0" or int(line[4:7]) < 1:
            continue
        rows.setdefault(int(line[4:7]), []).append((int(line[:3]), line[69:78].strip(), line[78:80].strip()))
    result = {}
    for z in range(1, 119):
        stable = [a for a, t, _ in rows[z] if t == "stbl"]
        # A "#" marks a half-life estimated from trends, not measured; "<" and ">" are only limits.
        measured = [(float(t.lstrip("~")) * SECONDS[u], -a, a, float(t.lstrip("~")), u) for a, t, u in rows[z]
                    if re.fullmatch(r"~?[\d.]+", t) and (z, a) not in UNCONFIRMED]
        seconds, _, mass, value, unit = max(measured)
        result[z] = {"stable": stable, "longest": mass, "halfLife": half_life_text(value, unit), "years": seconds / YEAR}
    return result


# MARK: Building

def entry(value=None, source=None, kind=None, note=None):
    fields = {"value": value, "kind": kind, "source": source, "note": note}
    return {k: v for k, v in fields.items() if v is not None}


def missing(z, note=None):
    # Nobody has made enough of these to weigh, melt or bond: At and Fr, and everything from fermium on.
    return entry(kind="notMeasured" if z >= 100 or z in (85, 87) else "noValue", note=note)


def affinities(text):
    text = text[text.index("!Z!!"):]
    found = {}
    for row in text.split("\n|-")[1:]:
        cells = [re.sub(r'data-sort-value="[^"]*"\|?', "", c) for c in re.split(r"\|\||\n\|", row) if c.strip()]
        if not cells or not re.fullmatch(r"\d+", strip(cells[0])) or len(cells) < 5:
            continue
        z, isotope = int(strip(cells[0])), strip(cells[1])
        if z in found or z > 118 or isotope.endswith("−"):
            continue
        value = strip(cells[3]).replace("−", "-").replace(" ", "").rstrip("†")
        theory = "Felfli" in row.split("<!--")[0] or re.search(r"\b(est|calc)\.", strip(" ".join(cells[5:])))
        found[z] = (float(re.sub(r"\(\d+\)", "", value)), bool(theory))
    return found


def main(folder, elements_path):
    load = lambda name: open(os.path.join(folder, name), encoding="utf-8").read()
    elements = json.load(open(elements_path, encoding="utf-8"))
    origins = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "name_origins.json"), encoding="utf-8"))
    pubchem = {int(r["AtomicNumber"]): r for r in csv.DictReader(load("pubchem.csv").splitlines())}
    boxes = {int(f["number"]): f for f in (infobox_fields(v["text"]) for v in json.loads(load("infobox.json")).values())}
    found = discoveries(load("timeline.wiki"))
    affinity = affinities(load("ea.wiki"))
    nuclides = isotopes(os.path.join(folder, "nubase.txt"))
    old_en = json.loads(load("old_electronegativity.json"))

    weights = {}
    for row in re.split(r"<tr", load("weights.html")):
        text = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]*>", " ", row)))
        if m := re.search(r"> (\d+) ([A-Z][a-z]?) \w+ ([\d.]+) ± ([\d.]+)", text):
            weights[int(m[1])] = (m[2], float(m[3]), m[4])
    nist = {}
    for z, value in re.findall(r"Atomic Number = (\d+).*?Standard Atomic Weight = ([^\n]*)", load("nist.txt"), flags=re.S):
        nist.setdefault(int(z), value.replace("&nbsp;", "").strip())

    db = sqlite3.connect(f"file:{os.path.join(folder, 'elements.db')}?mode=ro", uri=True)
    db.row_factory = sqlite3.Row
    book = {r["atomic_number"]: r for r in db.execute("select * from elements")}
    energies = {r["atomic_number"]: r for r in db.execute("select * from ionizationenergies where ion_charge = 0")}
    phases = {}
    preferred = {15: "white", 34: "gray", 16: "monoclinic", 50: "white"}
    for r in db.execute("select * from phasetransitions"):
        if r["atomic_number"] not in preferred or r["allotrope"] == preferred[r["atomic_number"]]:
            phases[r["atomic_number"]] = r
    oxidation = {}
    for r in db.execute("select * from oxidationstates where category = 'main'"):
        oxidation.setdefault(r["atomic_number"], []).append(r["oxidation_state"])

    def box_value(z, key, comment, source="wikipediaInfobox"):
        box = boxes[z]
        value, span = number(box.get(key, ""))
        if value is None:
            return None
        uncertain = z >= 104 or re.search(UNCERTAIN, box.get(comment, ""))
        note = f"Range: {span}" if span else None
        return entry(value, source, "predicted" if uncertain else None, note)

    out = []
    for e in elements:
        z = e["number"]
        p, box, b, iso, d = pubchem[z], boxes[z], book[z], nuclides[z], found[z]
        assert e["symbol"] == box["symbol"] == b["symbol"] == p["Symbol"], z
        assert e["name"] in (d["name"], SPELLINGS.get(d["name"])), (d["name"], e["name"])
        assert d["year"] is not None and (d["isolated"] is None or d["isolated"] >= d["year"]), z

        if z in weights:
            symbol, weight, uncertainty = weights[z]
            assert symbol == e["symbol"]
            mass = entry(weight, "ciaaw", note=f"±{uncertainty}")
        else:
            mass = entry(iso["longest"], "nubase", note="Mass number of the longest-lived known isotope: there is no standard atomic weight")

        # Electronegativity
        if p["Electronegativity"]:
            en = entry(float(p["Electronegativity"]), "pubchem")
            if z in (85, 87) or z >= 95:
                en["kind"] = "predicted"
        elif old_en.get(str(z)) is not None and z < 95:
            en = entry(old_en[str(z)], "periodicTableJSON", note="Uncertain" if z in (61, 65, 70) else None)
        elif z in (2, 10, 18):
            en = entry(kind="notApplicable", note="Not defined: it forms no ordinary compounds")
        else:
            en = missing(z)

        # Radii
        if b["covalent_radius_cordero"]:
            covalent = entry(b["covalent_radius_cordero"], "cordero", "predicted" if z in (85, 86, 87) else None,
                             {6: "Average of its three bonding types", 25: "Average of low and high spin",
                              26: "Average of low and high spin", 27: "Average of low and high spin"}.get(z))
        else:
            covalent = entry(b["covalent_radius_pyykko"], "pyykko", "predicted")
        waals = entry(b["vdw_radius"], "crcRadii", "predicted" if z == 87 or z >= 100 else None) if b["vdw_radius"] else missing(z)

        # First ionization energy, in eV
        if z in energies:
            r = energies[z]
            theory = (r["is_theoretical"] or r["is_semi_empirical"]) and z != 1
            ionization = entry(round(r["ionization_energy"], 4), "nistASD", "predicted" if theory else None)
        else:
            value, _ = number(box["ionization energy 1"])
            ionization = entry(round(value / KJ_PER_EV, 2), "wikipediaInfobox", "predicted")

        # Electron affinity, in eV
        if z in affinity:
            value, theory = affinity[z]
            if value > 0:
                electron = entry(value, "wikipediaAffinity", "predicted" if theory else None)
            else:
                electron = entry(None, "wikipediaAffinity", "notApplicable", "None: it does not hold an extra electron"
                                 + (" (predicted)" if z >= 84 else ""))
        else:
            electron = missing(z)

        # Melting and boiling points, in kelvins
        r = phases.get(z)
        melting = box_value(z, "melting point K", "melting point comment")
        if r and r["melting_point"] and z < 100:
            melting = entry(r["melting_point"], "crcPhases", "predicted" if z in (85, 87) else None)
        boiling = box_value(z, "boiling point K", "boiling point comment")
        if r and r["boiling_point"] and z < 100:
            uncertain = re.search(UNCERTAIN, box.get("boiling point comment", ""))
            boiling = entry(round(r["boiling_point"], 3), "crcPhases", "predicted" if uncertain else None)
        if z == 2:
            melting = entry(None, "crcPhases", "notApplicable", "None at normal pressure: it stays liquid")
        if z == 6:
            melting = entry(None, "crcPhases", "notApplicable", "None at normal pressure: it turns straight to gas")
            boiling["note"] = "Sublimes: turns straight from solid to gas"
        if z == 33:
            melting["note"] = "Under pressure: at normal pressure it sublimes"
            boiling["note"] = "Sublimes: turns straight from solid to gas"
        for r, name in ((melting, "melting"), (boiling, "boiling")):
            if z in (15, 16, 34, 50) and r:
                r["note"] = preferred[z].capitalize() + " form"

        # Density near 25 °C, in g/cm³
        if z in (85, 87) or z >= 100:
            density = box_value(z, "density gpcm3nrt", "density gpcm3nrt comment")
            density["kind"] = "predicted"
        else:
            density = entry(round(b["density"], 7), "crcDensity")

        # Phase at 25 °C
        if z in (85, 87) or z >= 100:
            phase = entry(box["phase"], "wikipediaInfobox", "predicted")
        else:
            phase = entry(p["StandardState"].lower(), "pubchem")
            assert phase["value"] in ("solid", "liquid", "gas")

        # Oxidation states
        if z in oxidation:
            states = entry(sorted(oxidation[z]), "wikipediaOxidation")
        elif z in (2, 10, 18):
            states = entry(None, "wikipediaOxidation", "notApplicable", "None known in ordinary compounds")
        elif z == 86:
            states = entry(None, "wikipediaOxidation", "notApplicable", "None common")
        else:
            listed = sorted({int(s) for s in re.findall(r"-?\d+", p["OxidationStates"])} - {0})
            states = entry(listed, "pubchem", "predicted") if listed else missing(z)

        # Natural occurrence: primordial if any isotope lives long enough to survive from the Earth's formation.
        if iso["stable"] or iso["years"] >= 7e8:
            occurrence = "primordial"
        else:
            occurrence = "trace" if z <= 94 else "synthetic"

        data = {k: e[k] for k in ("number", "symbol", "name", "period", "group", "block", "category", "electronConfiguration")}
        data |= {
            "atomicMass": mass, "phase": phase,
            "electronegativity": en, "covalentRadius": covalent, "vanDerWaalsRadius": waals,
            "ionizationEnergy": ionization, "electronAffinity": electron, "oxidationStates": states,
            "meltingPoint": melting or missing(z), "boilingPoint": boiling or missing(z), "density": density,
            "discoveryYear": d["year"], "discoverers": d["by"], "isolationYear": d["isolated"], "isolators": d["isolatedBy"],
            "nameOrigin": origins[e["symbol"]], "occurrence": occurrence, "stableIsotopes": iso["stable"],
            "longestLivedIsotope": None if iso["stable"] else {"massNumber": iso["longest"], "halfLife": iso["halfLife"]},
        }
        for value in data.values():   # "predicted" is for elements nobody has seen in bulk; the rest are estimates
            if isinstance(value, dict) and value.get("kind") == "predicted" and z < 100:
                value["kind"] = "estimated"
        out.append(data)

        # Cross-checks
        def differs(label, ours, theirs, tolerance):
            if ours and theirs and abs(float(ours) / float(theirs) - 1) > tolerance:
                print(f"CHECK {e['symbol']} {label}: using {ours}, other source {theirs}")
        if z in weights and nist.get(z):
            numbers = [float(x) for x in re.findall(r"\d+\.\d+|\d+", re.sub(r"\(\d+\)", "", nist[z]))]
            differs("atomic weight (NIST)", weights[z][1], sum(numbers) / len(numbers), 0.0005)
        differs("electronegativity (CRC)", en.get("value"), b["en_pauling"], 0.05)
        differs("ionization energy (PubChem)", ionization.get("value"), p["IonizationEnergy"] or None, 0.02)
        if (melting or {}).get("value"):
            differs("melting point (PubChem)", melting["value"], p["MeltingPoint"] or None, 0.02)
        if (boiling or {}).get("value"):
            differs("boiling point (PubChem)", boiling["value"], p["BoilingPoint"] or None, 0.03)
        if density.get("value") and p["StandardState"] != "Gas":
            differs("density (PubChem)", density["value"], p["Density"] or None, 0.03)

    with open(elements_path, "w", encoding="utf-8") as handle:
        handle.write("[\n" + ",\n".join("  " + json.dumps(e, ensure_ascii=False) for e in out) + "\n]\n")


main(*sys.argv[1:])
