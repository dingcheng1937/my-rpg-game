"""Compile the offline 6.83d hero book from the checked local map and base fields."""
import argparse
import io
import json
from pathlib import Path
import re

from build import EDITOR, ROOT, read_source, scenario
from roster import require, roster, table

OUTPUT = ROOT / "scenes/hero_lab/roster_data.gd"
# Passive skills can have research keys and even a mana cost (Reincarnation).
PASSIVES = set("""
ACac A0N5 A0DW AHab A01K A0DJ A00J A0DZ A0A8 A18X A00K A1CD A2X2 A088 A0YK A0DB
A19Q A0CY A041 A062 A03S A03U A0O0 A0MX A00V A1IQ A0CL A022 A0KY A0VC A06A A0BD
A0O3 A0QW A0QQ A0RO A13T A0M3 A0FV A27V A2EY A2E4 A03P A03Q A086 AUav AOcr A01Y
A0JJ A0CZ A081 A1A3 A0MM A1E6 A04E A01N A060 A06D A0G5 A0CG A0BR A0FU A0FA A0C6
A0I8 A0MG A0FX A0NA A0IF A0N7 A0MW AIcd A1HR A02C A0MY A0VX A03N A03E A0BK A0SS
""".split())
# When the script teaches a separate command, use that command's cost, range
# and cooldown. Keep the researched object as the stable kit identifier.
COMMANDS = {"A21L": "A21N", "A2AI": "A0AR", "A2VO": "A2UM", "A08E": "A08C", "A2UO": "AHfa"}
BALANCE = {"ustr": "STR", "uagi": "AGI", "uint": "INT", "ustp": "STRplus",
           "uagp": "AGIplus", "uinp": "INTplus", "udef": "def", "umvs": "spd",
           "uhpr": "regenHP", "umpr": "regenMana", "uhpm": "HP", "umpm": "manaN"}
WEAPONS = {"ua1b": "dmgplus1", "ua1d": "dice1", "ua1s": "sides1", "ua1r": "rangeN1",
           "ua1c": "cool1", "ucpt": "castpt", "ucbs": "castbsw", "udp1": "dmgpt1",
           "ubs1": "backSw1"}
ATTRIBUTE = {"力量": "STR", "敏捷": "AGI", "智力": "INT"}


def strings(raw, leveled):
    """Keep only field values relevant to display. Do not export script text."""
    reader = io.BytesIO(raw)

    def number():
        return int.from_bytes(reader.read(4), "little")

    def code():
        return reader.read(4).decode("latin1").rstrip("\0")

    require(number() == 2, "Unexpected object table version")
    result = {}
    for _ in range(2):
        for _ in range(number()):
            base, custom = code(), code()
            fields = {}
            for _ in range(number()):
                key, kind = code(), number()
                if leveled:
                    number()
                    number()
                if kind == 3:
                    start = reader.tell()
                    end = raw.index(0, start)
                    reader.seek(end + 1)
                    if key in {"ahky", "arhk", "upra", "upro", "aart", "arar", "uico"}:
                        fields[key] = raw[start:end].decode("utf8")
                else:
                    number()
                code()
            result[custom or base] = fields
    require(reader.tell() == len(raw), "Incomplete object data")
    return result


def defaults(folder, name):
    """Only numeric base fields absent from 6.83d overrides are needed."""
    cells = {}
    y = 0
    for line in (folder / (name + ".slk")).read_text("latin1").splitlines():
        m = re.match(r'^C;X(\d+);(?:Y(\d+);)?K(.*)$', line)
        if m:
            x, row, value = m.groups()
            if row:
                y = int(row)
            try:
                value = round(float(value), 6)
            except ValueError:
                value = value.strip('" ')
            cells.setdefault(y, {})[x] = value
    header = cells.pop(1)
    return {r["1"]: {header[x]: v for x, v in r.items() if x in header}
            for r in cells.values() if "1" in r}


def default_keys(folder):
    out = {}
    for source in sorted(folder.glob("*abilitystrings.txt")):
        for part in re.split(r'\r?\n\[', '\n' + source.read_text("latin1")):
            m = re.search(r'^([a-zA-Z0-9]{4})\].*?^Hotkey="?([A-Za-z])', part, re.I | re.S | re.M)
            if m:
                out[m[1]] = m[2].upper()
    return out


def number(value):
    if value == "-":  # An explicit empty numeric cell in the engine table.
        return 0
    require(isinstance(value, (int, float)), f"Invalid number {value!r}")
    return int(value) if value == int(value) else value


def hero_stats(unit, balance, weapons):
    stats = {}
    for fields, bases in [(BALANCE, balance), (WEAPONS, weapons)]:
        base = bases[unit["base"]]
        for key, field in fields.items():
            stats[key] = number(unit.get(key, base[field]))
    return stats


def spell_info(raw, name, slot, objects, strings_by_id, slk, keys):
    learn = objects[raw]
    command = COMMANDS.get(raw, raw)
    spell = objects[command]
    base = slk[spell["base"]]
    fields = strings_by_id[raw]
    key = (strings_by_id[command].get("ahky") or fields.get("ahky") or
           fields.get("arhk") or keys.get(spell["base"], ""))
    count = learn.get("alev", {}).get("0", 3 if slot == 3 else 4)
    if raw in PASSIVES:
        key = ""
    else:
        require(len(key) == 1, f"Missing key {raw}")

    def values(tag, field):
        result = []
        for rank in range(1, count + 1):
            value = spell.get(tag, {}).get(str(rank), base.get(field + str(rank), 0))
            result.append(number(value))
        return result

    return {"id": raw, "name": name, "key": key, "command": command,
            "min_level": learn.get("arlv", {}).get("0", 6 if slot == 3 else 1),
            "step": learn.get("alsk", {}).get("0", 5 if slot == 3 else 2),
            "mp": values("amcs", "Cost"), "cd": values("acdn", "Cool"),
            "reach": values("aran", "Rng")}


def generate(editor):
    source, _, _, order, plans = read_source()
    archive = scenario(source.read_bytes())
    labels = strings(archive.read_file("war3map.w3u"), False)
    buttons = strings(archive.read_file("war3map.w3a"), True)
    folder = editor / "share/zh-CN/mpq/units"
    balance = defaults(folder, "unitbalance")
    weapons = defaults(folder, "unitweapons")
    spell_defaults = defaults(folder, "abilitydata")
    keys = default_keys(folder)
    spells = table("reference/6.83d/abilities.json")
    items = table("reference/6.83d/items.json")
    result = {}
    for code, row, kit, unit, _ in roster():
        stats = hero_stats(unit, balance, weapons)
        if code == "O00P":
            # MorphlingUnitFix_OnEnterMap grants I00E to remove the extra HP.
            for key in items["I00E"]["iabi"]:
                stats["uhpm"] += spells[key]["Ilif"]["1"]
        require(stats["uhpm"] == 150, code + ": unexpected base HP")
        tavern = row["本地酒馆"]
        primary = labels[code].get("upra", balance[unit["base"]]["Primary"])
        require(ATTRIBUTE[tavern[:2]] == primary, code + ": primary attribute changed")
        names = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", labels[code].get("upro", ""))
        aliases = list(dict.fromkeys(s.strip() for s in names.split(",") if s.strip()))
        skills = [spell_info(key, name, i, spells, buttons, spell_defaults, keys)
                  for i, (key, name) in enumerate(kit.items())]
        steps = [list(kit).index(s) if s else -1 for s in plans[code]]
        result[code] = {"name": row["英雄"], "title": row["英文称号（6.83d）"],
                        "aliases": aliases, "tavern": row["6.83d酒馆ID"], "attribute": tavern[:2],
                        "team": tavern[3:5], "stats": stats, "steps": steps, "skills": skills}
    require(len(result) == 112 and sum(len(h["skills"]) for h in result.values()) == 448,
            "Incomplete roster")
    require(PASSIVES <= {s["id"] for h in result.values() for s in h["skills"]}, "Invalid passive set")
    return {code: result[code] for code in order}


def format_gd(roster_by_id):
    def literal(obj):
        return json.dumps(obj, ensure_ascii=False, separators=(", ", ": "))

    lines = ["# Generated by tools/dota/practice/catalog.py. Do not edit.", "extends RefCounted",
             "", "const HEROES := {"]
    for code, hero in roster_by_id.items():
        fields = {k: v for k, v in hero.items() if k not in ("skills", "stats", "steps")}
        lines.append(f'\t"{code}": ' + literal(fields)[:-1] + ",")
        lines.append('\t\t"stats": ' + literal(hero["stats"]) + ",")
        lines.append('\t\t"steps": ' + literal(hero["steps"]) + ', "skills": [')
        lines.extend("\t\t\t" + literal(skill) + "," for skill in hero["skills"])
        lines.append("\t\t]},")
    return "\n".join(lines + ["}", ""])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--editor", type=Path, default=EDITOR)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    heroes = generate(args.editor)
    text = format_gd(heroes)
    if args.check:
        require(OUTPUT.read_text("utf8") == text, "Regenerate " + str(OUTPUT))
    else:
        OUTPUT.parent.mkdir(exist_ok=True)
        OUTPUT.write_text(text, encoding="utf8", newline="\n")
    print(f"6.83d: {len(heroes)} heroes, 448 learn buttons. {OUTPUT}")
