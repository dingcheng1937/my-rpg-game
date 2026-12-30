"""Build the complete offline Dota 1 (OpenDotA 6.83d) replica catalog.

Sources are the verified reference tables under data/dota/reference/6.83d and
the 112-hero index in data/dota/catalog. Nothing here modifies the baseline
game tables or their Godot scripts; this is the data foundation for the
dota1-full-replica branch.

Missing inherited fields stay missing (never treated as zero). Raw Warcraft
object-editor fields are preserved alongside a small semantic projection.
"""
import argparse
import csv
import json
from pathlib import Path
import sys

import heroes as hero_tools

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/dota"
SOURCE = DATA / "reference/6.83d"
OUT = DATA / "replica"
GODOT_DATA = ROOT / "scenes/frontline/replica_data.gd"

# Field codes verified against data/dota/reference/6.83d/opendota-683d.json,
# data/dota/reference/openobjects-2.6/openobjects-26.json and lanes-683d.md.
UNIT_SEMANTIC = {
    "ustr": "str", "ustp": "str_gain",
    "uagi": "agi", "uagp": "agi_gain",
    "uint": "intel", "uinp": "intel_gain",
    "uhpm": "hp", "umpm": "mp", "udef": "armor", "uhpr": "hp_regen",
    "umvr": "mp_regen", "umvs": "speed", "uacq": "acquire",
    "ua1b": "attack_base", "ua1d": "attack_dice", "ua1s": "attack_sides",
    "ua1c": "attack_period", "ua1r": "attack_range", "ua1z": "projectile_speed",
    "udp1": "attack_point", "ubs1": "attack_backswing",
    "ucpt": "cast_point", "ucbs": "cast_backswing",
    "usrg": "sight_day", "usin": "sight_night", "ucol": "collision",
    "usca": "scale", "ugol": "gold", "umxp": "xp", "ulev": "level",
    "uabi": "abilities", "uhab": "hero_abilities", "useu": "taverns",
}
# Neutral camp families identifiable from 6.83d unit IDs and base classes.
# Each base is a Warcraft stock unit reused by the neutral monster variants.
NEUTRAL_BASES = {
    "narg": "蜘蛛", "nbdk": "黑暗巨魔", "nbdo": "狗头人", "nbds": "狗头人首领",
    "ncen": "半人马", "ndru": "德鲁伊", "nggr": "石头巨人", "ngst": "幽魂",
    "nahy": "水元素", "ninf": "地狱火", "nmtw": "鱼人", "nlv1": "巨魔",
    "nlp1": "豺狼人", "nowb": "枭兽", "npn1": "黑龙", "npn4": "红龙",
    "nsat": "萨特", "nsce": "骷髅", "nsca": "骷髅弓手", "nsgg": "远古野怪",
    "nspr": "树妖", "nftb": "森林巨魔", "nwlg": "狼", "nwrg": "食人魔",
    "nech": "中立小生物", "nqb3": "野猪", "nglm": "石像鬼", "ngz4": "远古巨兽",
    "nspb": "蜘蛛", "ntor": "巨魔", "nfac": "不死生物", "ncrb": "甲虫",
    "nthl": "树人", "nenp": "幽灵", "nwe1": "元素", "npn5": "绿龙", "npn6": "蓝龙",
}
NON_MONSTER_BASES = {"nheb", "ntav", "nwad", "nweu", "nwlg2", "nbwm"}
# Verified against data/dota/reference/6.83d/opendota-683d.json (A0EY Cost/Cool
# correspond to amcs/acdn in the raw object-editor table).
ABILITY_SEMANTIC = {
    "amcs": "mana_cost", "acdn": "cooldown", "aare": "area",
    "aran": "range", "adur": "duration", "ahdu": "hero_duration",
    "alev": "max_levels", "alsk": "required_level", "abuf": "buff_ids",
}

# Lane creep numbers verified in docs/frontline/lanes-683d.md (6.83d rule set).
LANE_CREEPS = {
    "melee": {"name": "近战小兵", "hp": 550, "damage_min": 19, "damage_max": 23,
              "armor": 2.0, "attack_range": 100, "attack_period": 1.0, "speed": 325,
              "gold_min": 38, "gold_max": 48, "xp": 62, "attack_type": "unarmored",
              "hp_growth": 10, "damage_growth": 1, "growth_seconds": 450},
    "ranged": {"name": "远程小兵", "hp": 300, "damage_min": 21, "damage_max": 26,
               "armor": 0.0, "attack_range": 500, "attack_period": 1.0, "speed": 325,
               "gold_min": 43, "gold_max": 53, "xp": 41, "attack_type": "unarmored",
               "hp_growth": 10, "damage_growth": 2, "growth_seconds": 450},
    "siege": {"name": "攻城车", "hp": 550, "damage_min": 35, "damage_max": 46,
              "armor": 0.0, "attack_range": 690, "attack_period": 2.7, "speed": 325,
              "gold_min": 66, "gold_max": 80, "xp": 88, "attack_type": "fortified",
              "hp_growth": 0, "damage_growth": 0, "growth_seconds": 450},
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(name):
    return json.loads((SOURCE / name).read_text("utf-8-sig"),
                      object_pairs_hook=hero_tools.unique_keys)


def flatten(table):
    """Resolve one inheritance level; never invent values for missing parent fields."""
    result = {}
    for code, row in table.items():
        merged = {}
        parent = row.get("base")
        if parent and parent != code and parent in table:
            merged.update(table[parent])
            merged.pop("base", None)
        merged.update(row)
        result[code] = merged
    return result


def roster():
    with (DATA / "catalog/dota-heroes-26-vs-683d.csv").open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.DictReader(f))
    require(len(rows) == 112, f"expected 112 heroes in catalog, got {len(rows)}")
    return rows


def semantic(raw, mapping):
    return {label: raw[code] for code, label in mapping.items() if code in raw}


def build_heroes(units, rows):
    result = {}
    for row in rows:
        code = row["6.83d英雄ID"]
        require(code in units, f"hero {code} missing from units table")
        raw = units[code]
        skill_ids = row["6.83d技能ID（原顺序）"].split(" / ")
        skill_names = row["本地技能名（原顺序）"].split(" / ")
        require(len(skill_ids) == len(skill_names) == 4, f"{code} skill slot count")
        result[code] = {
            "id": code,
            "name": row["英雄"],
            "english": row["英文称号（6.83d）"],
            "local_id": row["本地英雄ID"],
            "tavern_id": row["6.83d酒馆ID"],
            "tavern": row["本地酒馆"],
            "stats": semantic(raw, UNIT_SEMANTIC),
            "skills": [{"index": i, "id": sid, "name": name}
                       for i, (sid, name) in enumerate(zip(skill_ids, skill_names))],
        }
    return result


def build_abilities(abilities):
    result = {}
    for code, raw in abilities.items():
        fields = {k: v for k, v in raw.items() if k != "base"}
        levels = max((int(lvl) for v in fields.values() if isinstance(v, dict)
                      for lvl in v if str(lvl).isdigit()), default=0)
        result[code] = {"id": code, "base": raw.get("base", code), "levels": levels,
                        "semantic": semantic(fields, ABILITY_SEMANTIC), "fields": fields}
    return result


def build_units(units, hero_ids):
    result = {}
    for code, raw in units.items():
        fields = {k: v for k, v in raw.items() if k != "base"}
        base = raw.get("base", code)
        if code in hero_ids:
            kind, family = "hero", None
        elif (code[0] == "n" and base not in NON_MONSTER_BASES
              and any(field in raw for field in ("uhpm", "ulev", "ugol", "umxp"))):
            kind, family = "neutral", NEUTRAL_BASES.get(base, "其他")
        else:
            kind, family = "other", None
        result[code] = {
            "id": code, "base": base, "kind": kind, "family": family,
            "stats": semantic(raw, UNIT_SEMANTIC), "fields": fields,
        }
    return result


def build_items(items, recipes):
    flat = flatten(items)
    shop = json.loads((DATA / "game/items.json").read_text("utf-8-sig"))["items"]
    return {
        # Raw 6.83d object-editor item table (997 WC3 object IDs).
        "items": {code: {"id": code, "base": raw.get("base", code),
                         "fields": {k: v for k, v in raw.items() if k != "base"}}
                  for code, raw in flat.items()},
        # Project shop catalog (192 named items) that recipe shop_id refers to.
        "shop": shop,
        # 92 trigger recipe rules; inputs use 6.83d trigger item names.
        "recipes": recipes,
    }


def build_creeps(units):
    neutral = {
        code: {"id": code, "family": row["family"], "stats": row["stats"]}
        for code, row in units.items() if row["kind"] == "neutral"
    }
    return {"lane": LANE_CREEPS, "neutral": neutral}


def write_json(target, data):
    text = json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
    target.write_bytes(text.replace("\r\n", "\n").encode("utf-8"))


def build():
    units_raw, abilities_raw, items_raw = read("units.json"), read("abilities.json"), read("items.json")
    recipes = read("recipes.json")
    units = flatten(units_raw)
    heroes = build_heroes(units, roster())
    catalog = {
        "heroes": heroes,
        "abilities": build_abilities(abilities_raw),
        "units": build_units(units, set(heroes)),
        "items": build_items(items_raw, recipes),
        "creeps": build_creeps(build_units(units, set(heroes))),
    }
    require(len(heroes) == 112, "hero count mismatch")
    require(len(catalog["abilities"]) == 4374, "ability count mismatch")
    require(len(catalog["units"]) == 1923, "unit count mismatch")
    require(len(catalog["items"]["items"]) == 997, "item count mismatch")
    require(len(catalog["items"]["recipes"]) == 92, "recipe count mismatch")
    require(sum(len(h["skills"]) for h in heroes.values()) == 448, "skill slot count mismatch")
    OUT.mkdir(parents=True, exist_ok=True)
    for name in ("heroes", "abilities", "units", "items", "creeps"):
        write_json(OUT / f"{name}.json", catalog[name])
    return catalog


def render_godot(catalog):
    """Emit a runtime loader with compact JSON resources under res://."""
    lines = [
        "extends RefCounted",
        "## Generated from data/dota/replica/*.json by python tools/dota/replica.py --write.",
        "## Complete Dota 1 (OpenDotA 6.83d) numeric catalog. Edit the reference tables, not this file.",
        "",
        "const BASE := \"res://data/dota/replica/\"",
        "const COUNTS := {",
        f"\t\"heroes\": {len(catalog['heroes'])},",
        f"\t\"abilities\": {len(catalog['abilities'])},",
        f"\t\"units\": {len(catalog['units'])},",
        f"\t\"items\": {len(catalog['items']['items'])},",
        f"\t\"shop\": {len(catalog['items']['shop'])},",
        f"\t\"recipes\": {len(catalog['items']['recipes'])},",
        f"\t\"lane_creeps\": {len(catalog['creeps']['lane'])},",
        f"\t\"neutral_units\": {len(catalog['creeps']['neutral'])}",
        "}",
        "static var _cache := {}",
        "",
        "static func load_table(name: String) -> Dictionary:",
        "\tif _cache.has(name):",
        "\t\treturn _cache[name]",
        "\tvar path := BASE + name + \".json\"",
        "\tvar file := FileAccess.open(path, FileAccess.READ)",
        "\tif file == null:",
        "\t\tpush_warning(\"Replica catalog missing: \" + path)",
        "\t\treturn {}",
        "\tvar parsed = JSON.parse_string(file.get_as_text())",
        "\tfile.close()",
        "\tvar result: Dictionary = parsed if parsed is Dictionary else {}",
        "\t_cache[name] = result",
        "\treturn result",
        "",
        "static func hero(id: String) -> Dictionary:",
        "\treturn load_table(\"heroes\").get(id, {})",
        "",
        "static func ability(id: String) -> Dictionary:",
        "\treturn load_table(\"abilities\").get(id, {})",
        "",
        "static func unit(id: String) -> Dictionary:",
        "\treturn load_table(\"units\").get(id, {})",
        "",
        "static func item(id: String) -> Dictionary:",
        "\treturn load_table(\"items\").get(\"items\", {}).get(id, {})",
        "",
        "static func shop() -> Array:",
        "\treturn load_table(\"items\").get(\"shop\", [])",
        "",
        "static func recipes() -> Array:",
        "\treturn load_table(\"items\").get(\"recipes\", [])",
        "",
        "static func lane_creep(kind: String) -> Dictionary:",
        "\treturn load_table(\"creeps\").get(\"lane\", {}).get(kind, {})",
        "",
        "static func neutral_units() -> Dictionary:",
        "\treturn load_table(\"creeps\").get(\"neutral\", {})",
        "",
        "static func hero_skills(id: String) -> Array:",
        "\treturn hero(id).get(\"skills\", [])",
    ]
    return ("\n".join(lines) + "\n").encode("utf-8")


def sync(write):
    """Validate the reference-derived catalog and keep generated files in sync."""
    catalog = build()
    expected = render_godot(catalog)
    stale = (not GODOT_DATA.exists() or
             GODOT_DATA.read_bytes().replace(b"\r\n", b"\n") != expected)
    for name in ("heroes", "abilities", "units", "items", "creeps"):
        target = OUT / f"{name}.json"
        if not target.exists():
            stale = True
        elif json.loads(target.read_text("utf-8-sig")) != catalog[name]:
            stale = True
    if stale and not write:
        raise ValueError("复刻数据集待同步，请执行 python tools/dota/manage.py build")
    if stale:
        OUT.mkdir(parents=True, exist_ok=True)
        for name in ("heroes", "abilities", "units", "items", "creeps"):
            write_json(OUT / f"{name}.json", catalog[name])
        GODOT_DATA.write_bytes(expected)
    print(f"复刻  {len(catalog['heroes'])} 名英雄，{len(catalog['abilities'])} 个技能，"
          f"{len(catalog['units'])} 个单位（{len(catalog['creeps']['neutral'])} 种野怪），"
          f"3 类小兵，{len(catalog['items']['items'])} 件物品，{len(catalog['items']['recipes'])} 条配方")
    return catalog


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true", help="rebuild catalog and Godot loader")
    mode.add_argument("--check", action="store_true", help="verify catalog and Godot loader are current")
    args = parser.parse_args()
    try:
        sync(args.write)
    except (ValueError, OSError, KeyError, csv.Error) as exc:
        parser.exit(1, f"replica: {exc}\n")


if __name__ == "__main__":
    main()
