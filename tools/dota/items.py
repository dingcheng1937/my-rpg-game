"""Validate the shared item table and generate the Godot shop catalogue.

Edit data/dota/game/items.json, then run python tools/dota/items.py --write.
Run with --check in tests to validate without changing files.
"""

import argparse
import json
import math
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data/dota/game/items.json"
OUTPUT = ROOT / "scenes/frontline/forge_data.gd"
FIELDS = {"index", "id", "name", "category", "price", "parts", "mods", "desc", "icon", "aliases"}
# Keys accepted by the stat accumulator in scenes/frontline/battle.gd.
MODIFIERS = {
    "str", "agi", "intel", "hp", "mp", "dmg", "armor", "ias", "speed", "speed_pct",
    "regen", "mana_pct", "hp_regen", "spell", "leech", "spell_leech", "block",
    "magic_resist", "evasion", "crit", "crit_chance",
}


def unique_fields(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def require(condition, message):
    if not condition:
        raise ValueError(message)


def label(value):
    return isinstance(value, str) and bool(value.strip()) and value.isprintable()


def validate_icon(path, item):
    require(label(path) and path.startswith("res://"), f"{item}: expected a res:// icon path")
    relative = path[6:]
    require("\\" not in relative and ":" not in relative
            and all(part not in ("", ".", "..") for part in relative.split("/")),
            f"{item}: invalid icon path {path!r}")
    icon = (ROOT / relative).resolve()
    require(icon.is_relative_to(ROOT) and icon.is_file(), f"{item}: missing or out-of-project icon {path}")
    # Windows accepts spelling differences that would break a case-sensitive export.
    require(icon.relative_to(ROOT).as_posix() == relative, f"{item}: mismatched icon path {path}")


def validate(data):
    require(isinstance(data, dict) and set(data) == {"schema_version", "categories", "items"},
            "expected schema_version, categories and items")
    require(type(data["schema_version"]) is int and data["schema_version"] == 1,
            "unsupported item schema version")
    categories, items = data["categories"], data["items"]
    require(isinstance(categories, list) and categories and all(map(label, categories))
            and len(set(categories)) == len(categories), "expected unique non-empty category names")
    require(isinstance(items, list) and items, "expected a non-empty items array")
    ids = set()
    for index, row in enumerate(items):
        ref = f"items[{index}]"
        require(isinstance(row, dict), f"{ref}: expected an object")
        require(set(row) == FIELDS, f"{ref}: missing or unknown fields {sorted(FIELDS ^ set(row))}")
        require(type(row["index"]) is int and row["index"] == index, f"{ref}: index must be {index}")
        item_id = row["id"]
        require(label(item_id) and re.fullmatch(r"[a-z][a-z0-9_]*", item_id), f"{ref}: invalid id")
        ref += f" ({item_id})"
        require(item_id not in ids, f"{ref}: duplicate id")
        ids.add(item_id)
        require(label(row["name"]) and label(row["desc"]), f"{ref}: invalid name or description")
        category = row["category"]
        require(type(category) is int and -1 <= category < len(categories), f"{ref}: invalid category")
        price = row["price"]
        require(type(price) is int and 0 <= price < 2**63 and (price or category == -1),
                f"{ref}: expected a positive gold price, or zero for special items")
        parts = row["parts"]
        require(isinstance(parts, list) and (not parts or 2 <= len(parts) <= 6),
                f"{ref}: expected zero or 2–6 parts")
        for part in parts:
            require(type(part) is int and 0 <= part < len(items), f"{ref}: unknown part {part!r}")
        aliases = row["aliases"]
        require(isinstance(aliases, list) and all(map(label, aliases)), f"{ref}: invalid aliases")
        require(isinstance(row["mods"], dict), f"{ref}: expected an object for mods")
        for key, value in row["mods"].items():
            require(key in MODIFIERS, f"{ref}: unknown modifier {key!r}")
            require((type(value) is int and -(2**63) <= value < 2**63)
                    or (type(value) is float and math.isfinite(value)), f"{ref}: invalid {key} value")
        validate_icon(row["icon"], ref)
    require(any(row["category"] >= 0 for row in items), "no purchasable items")

    # A repeated ingredient costs twice. Only a reference on the current path is a cycle.
    done = set()
    path = []

    def visit(index):
        if index in done:
            return
        if index in path:
            cycle = path[path.index(index):] + [index]
            raise ValueError("recipe cycle: " + " -> ".join(items[i]["id"] for i in cycle))
        path.append(index)
        row = items[index]
        for part in row["parts"]:
            visit(part)
            require(row["category"] == -1 or items[part]["category"] >= 0,
                    f"{row['id']}: unavailable part {part}")
        if row["parts"]:
            total = sum(items[i]["price"] for i in row["parts"])
            require(total == row["price"], f"{row['id']}: parts cost {total}, price is {row['price']}")
        path.pop()
        done.add(index)

    for index in range(len(items)):
        visit(index)


def literal(value):
    return json.dumps(value, ensure_ascii=False, allow_nan=False, separators=(",", ":"))


def generate(data):
    items = data["items"]
    products = [row["index"] for row in items if row["parts"]]
    minimum = min(row["price"] for row in items if row["category"] >= 0)
    lines = [
        "extends RefCounted",
        "## Generated from data/dota/game/items.json by python tools/dota/items.py --write.",
        "## Keep icon preloads explicit for the standalone resource collector.",
        f"const MIN_PRICE := {minimum}",
        f"const CATEGORIES := {literal(data['categories'])}",
        "const PRODUCTS := [",
    ]
    for start in range(0, len(products), 16):
        lines.append("\t" + ",".join(map(str, products[start:start + 16])) + ",")
    lines += ["]", "const ALIASES := {"]
    for row in items:
        if row["aliases"]:
            lines.append(f"\t{row['index']}:{literal(' '.join(row['aliases']))},")
    lines += ["}", "const ITEMS := ["]
    for row in items:
        fields = ("id", "name", "price", "parts", "category")
        raw = ", ".join(f'{literal(key)}:{literal(row[key])}' for key in fields)
        lines += [
            "\t{" + raw + f", # {row['index']}",
            f'\t\t"mods":{literal(row["mods"])}, "desc":{literal(row["desc"])},',
            '\t\t"icon":preload(' + literal(row["icon"]) + ")},",
        ]
    return "\n".join(lines + ["]", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--check", action="store_true", help="validate JSON and check for stale output")
    group.add_argument("--write", action="store_true", help="validate JSON and regenerate forge_data.gd")
    args = parser.parse_args()
    try:
        data = json.loads(SOURCE.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_fields)
        validate(data)
        expected = generate(data)
        current = OUTPUT.read_text(encoding="utf-8") if OUTPUT.is_file() else None
        if expected != current:
            if args.check:
                print(f"Stale or missing {OUTPUT}. Run python tools/dota/items.py --write", file=sys.stderr)
                return 1
            require(OUTPUT.resolve().is_relative_to(ROOT), "generated file must stay in the project")
            print(f"Writing {OUTPUT.resolve()}", flush=True)
            OUTPUT.write_text(expected, encoding="utf-8", newline="\n")
    except (OSError, ValueError, RecursionError) as exc:
        print(f"{SOURCE}: {exc}", file=sys.stderr)
        return 1
    count = sum(bool(row["parts"]) for row in data["items"])
    print(f"Items OK: {len(data['items'])} items, {count} recipes, generated data in sync")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
