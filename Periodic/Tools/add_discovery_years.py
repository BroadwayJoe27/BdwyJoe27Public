"""Fills `discoveryYear` and `isolationYear` in elements.json from Wikipedia's
"Timeline of chemical element discoveries" (raw wikitext, saved to a file first).

Usage: python3 Tools/add_discovery_years.py timeline.txt PeriodicHelix/Resources/elements.json

- Elements known before modern chemistry: the "Earliest use" year; negative means BC. No isolation year.
- Modern discoveries: the "Observed" year, and the "Isolated" year if the table gives one.
"""
import json
import re
import sys


SPELLINGS = {"Caesium": "Cesium", "Aluminium": "Aluminum", "Sulphur": "Sulfur"}


def clean(cell):
    cell = re.sub(r"<!--.*?-->", "", cell, flags=re.S)
    cell = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", cell).replace("&nbsp;", " ")
    return re.sub(r"^\s*data-sort-value=[^|]*\|", "", cell).strip()


def year(text):
    match = re.search(r"\d{3,5}", text)
    if not match:
        return None
    return -int(match.group()) if re.match(r"[^\d]*\d+ BC", text) else int(match.group())


def parse(text):
    text = re.sub(r"<ref[^>]*/>", "", text)
    text = re.sub(r"<ref.*?</ref>", "", text, flags=re.S)
    ancient, modern = text.split("==Modern discoveries==")
    years = {}
    for section, is_modern in ((ancient, False), (modern, True)):
        for row in re.split(r"^\|-.*$", section, flags=re.M):
            cells = [clean(c) for c in re.split(r"^\||\|\|", row, flags=re.M)[1:]]
            if len(cells) < 4 or not re.fullmatch(r"\d{1,3}", cells[0]):
                continue
            isolated = year(cells[4]) if is_modern and len(cells) > 4 else None
            years[int(cells[0])] = (cells[1], year(cells[2]), isolated)
    return years


def main(timeline_path, elements_path):
    years = parse(open(timeline_path, encoding="utf-8").read())
    elements = json.load(open(elements_path, encoding="utf-8"))
    for element in elements:
        name, discovered, isolated = years[element["number"]]
        assert element["name"] in (name, SPELLINGS.get(name)), (name, element["name"])
        assert discovered is not None, name
        assert isolated is None or isolated >= discovered, name
        element["discoveryYear"] = discovered
        element["isolationYear"] = isolated
    with open(elements_path, "w", encoding="utf-8") as out:
        rows = ",\n".join("  " + json.dumps(e, ensure_ascii=False) for e in elements)
        out.write("[\n" + rows + "\n]\n")


main(*sys.argv[1:])
