"""Validated 6.83d learn slots. Slots 1..4 refer to learn buttons, not uhab order."""
import csv
import json
from pathlib import Path

DATA = Path(__file__).resolve().parents[3] / "data/dota"


def require(ok, why):
    if not ok:
        raise ValueError(why)


def table(path):
    return json.loads((DATA / path).read_text("utf8"))


def roster():
    manifest = table("manifest.json")
    with (DATA / manifest["catalog"]["heroes"]).open(encoding="utf-8-sig", newline="") as f:
        catalog = {r["6.83d英雄ID"]: r for r in csv.DictReader(f)}
    skills = table("catalog/hero-skills-683d.json")
    units = table("reference/6.83d/units.json")
    spells = table("reference/6.83d/abilities.json")
    require(len(catalog) == 112 and catalog.keys() == skills.keys(), "Expected all 112 map heroes")
    for code, kit in skills.items():
        row = catalog[code]
        raw = set(units[code]["uhab"]) - {"Aamk", "A0NR"}
        require(len(kit) == 4 and kit.keys() == raw == set(row["6.83d技能ID（原顺序）"].split(" / ")),
                code + ": foreign or missing skill")
        for i, (key, title) in enumerate(kit.items()):
            require(title and "待核" not in title, key + ": missing name")
            require(spells[key].get("arpx", {}).get("0", i) == i, key + ": wrong learn slot")
        yield code, row, kit, units[code], [spells[key] for key in kit]


def learn_steps(code, kit):
    """Spent by hero level. Leave spare points for the player's own stat choice."""
    plan = "1213141222433304"
    if code == "H00I":  # Divided We Stand at 3/10/17.
        plan = "12431112242333004"
    elif code == "H00U":  # 7 per orb, Invoke at 2/7/12/17.
        plan = "1423124312341231423123123"
    return [list(kit)[int(i) - 1] if i != "0" else None for i in plan]


def builds():
    result = {}
    for code, _, kit, _, spells in roster():
        steps = learn_steps(code, kit)
        for slot, (key, spell) in enumerate(zip(kit, spells)):
            req = spell.get("arlv", {}).get("0", 6 if slot == 3 else 1)
            gap = spell.get("alsk", {}).get("0", 5 if slot == 3 else 2)
            ranks = spell.get("alev", {}).get("0", 3 if slot == 3 else 4)
            taken = [level for level, k in enumerate(steps, 1) if k == key]
            require(len(taken) == ranks and all(level >= req + i * gap for i, level in enumerate(taken)),
                    f"{code} {key}: illegal learn sequence {taken}")
        result[code] = steps
    return result
