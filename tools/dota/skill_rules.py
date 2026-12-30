# -*- coding: utf-8 -*-
"""Compile the 112 x 4 = 448 executable hero skill rules for Dota 1 6.83d.

Usage:
    python tools/dota/skill_rules.py --write    # rebuild data/dota/replica/skill_behavior.json
    python tools/dota/skill_rules.py --check    # verify the generated JSON is current
"""
import argparse
import csv
import json
from pathlib import Path
import re
import sys

from rules_part1 import RULES_1
from rules_part2 import RULES_2
from rules_part3 import RULES_3
from rules_part4 import RULES_4

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/dota"
OUT = DATA / "replica/skill_behavior.json"
RULES = {}
for part in (RULES_1, RULES_2, RULES_3, RULES_4):
    RULES.update(part)

# Mana / cooldown fallbacks for the 6.83d abilities whose object-editor table
# does not carry amcs/acdn (trigger-driven spells). Grouped by behaviour shape.
def fallback_cost(target, ops):
    if target == "passive" or target == "aura" or "toggle" in ops or "rearm" in ops:
        return 0, 0.0
    if target == "self" and ("invuln" in ops or "stealth" in ops or "blink" in ops):
        return 60, 12.0
    if target == "unit":
        return 75, 10.0
    if target == "point":
        return 100, 12.0
    if target == "line" or target == "cone":
        return 90, 12.0
    return 75, 12.0


def level_array(text, rank_count=4):
    """Parse a slash-separated per-rank value list into a 4-element array.

    Ultimates and some 6.83d abilities only have 2-3 ranks; the last rank is
    repeated for the unused slot while the actual rank count is kept to drive UI.
    """
    parts = [p.strip() for p in text.split("/")]
    if len(parts) > rank_count or not parts:
        raise ValueError("too many ranks: " + text)
    while len(parts) < rank_count:
        parts.append(parts[-1])
    out = []
    for p in parts:
        try:
            out.append(float(p))
        except ValueError:
            out.append(p)  # formula such as maxhp*0.05 or str_steal
    return out


def parse_rule(skill_id, dsl):
    chunks = dsl.split("|")
    if len(chunks) < 3:
        raise ValueError("bad rule for " + skill_id)
    target, dtype, op_text = chunks[0], chunks[1], chunks[2]
    ops = {}
    extra = {}
    for item in op_text.split(":"):
        if "=" in item:
            key, value = item.split("=", 1)
            ops[key] = level_array(value) if "/" in value else _scalar(value)
        elif re.fullmatch(r"[ard]\d+(?:\.\d+)?", item):
            extra[item[0]] = float(item[1:])
        elif re.fullmatch(r"\d+(?:/\d+)*", item):
            ops["count"] = level_array(item) if "/" in item else _scalar(item)
        else:
            ops[item] = True
    for chunk in chunks[3:]:
        if "=" in chunk:
            key, value = chunk.split("=", 1)
            extra[key] = level_array(value) if "/" in value else _scalar(value)
        else:
            extra["flag_" + chunk] = True
    return target, dtype, ops, extra


def _scalar(value):
    try:
        return float(value)
    except ValueError:
        return value


def lvl(table, rank, default=0.0):
    """Read a level-keyed object field (1..4, or global 0) for a rank."""
    if not isinstance(table, dict):
        return default
    for key in (str(rank), rank, "1", 1, "0", 0):
        if key in table:
            val = table[key]
            if isinstance(val, list) and val:
                return val[min(rank - 1, len(val) - 1)]
            if isinstance(val, (int, float)):
                return float(val)
    return default


def build():
    with (DATA / "catalog/dota-heroes-26-vs-683d.csv").open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.DictReader(f))
    heroes = json.loads((DATA / "replica/heroes.json").read_text("utf-8"))
    abilities = json.loads((DATA / "replica/abilities.json").read_text("utf-8"))
    result = {}
    missing = []
    for row in rows:
        hid = row["6.83d英雄ID"]
        ids = row["6.83d技能ID（原顺序）"].split(" / ")
        names = row["本地技能名（原顺序）"].split(" / ")
        for slot, (sid, sname) in enumerate(zip(ids, names)):
            if sid not in RULES:
                missing.append(sid)
                continue
            target, dtype, ops, extra = parse_rule(sid, RULES[sid])
            ab = abilities[sid]
            sem = ab.get("semantic", {})
            mana = []
            cd = []
            mana_source = "object"
            cd_source = "object"
            for rank in range(1, 5):
                m = lvl(sem.get("mana_cost", {}), rank, -1.0)
                c = lvl(sem.get("cooldown", {}), rank, -1.0)
                if m < 0 or c < 0:
                    fm, fc = fallback_cost(target, ops)
                    if m < 0:
                        m = fm
                        mana_source = "fallback"
                    if c < 0:
                        c = fc
                        cd_source = "fallback"
                mana.append(m)
                cd.append(c)
            rng = extra.get("r", lvl(sem.get("range", {}), 1, 0.0))
            area = extra.get("a", lvl(sem.get("area", {}), 1, 0.0))
            duration = extra.get("d", lvl(sem.get("duration", {}), 1, 0.0))
            result[sid] = {
                "id": sid,
                "hero": hid,
                "hero_name": row["英雄"],
                "english": row["英文称号（6.83d）"],
                "slot": slot,
                "name": sname,
                "base": ab.get("base", sid),
                "target": target,
                "dtype": dtype,
                "mana": mana,
                "cd": cd,
                "mana_source": mana_source,
                "cd_source": cd_source,
                "range": rng,
                "area": area,
                "duration": duration,
                "ops": ops,
                "note": extra.get("n", ""),
            }
    if missing:
        raise ValueError("missing rules for %d skills: %s" % (len(missing), missing[:12]))
    if len(result) != 448:
        raise ValueError("expected 448 skill rules, got %d" % len(result))
    # Verify every hero has all four skills and numeric sanity
    for hid, h in heroes.items():
        for slot in h["skills"]:
            if slot["id"] not in result:
                raise ValueError("hero %s missing rule for %s" % (hid, slot["id"]))
    for sid, r in result.items():
        if not r["ops"]:
            raise ValueError("no ops for " + sid)
        if any(m < 0 for m in r["mana"]) or any(c < 0 for c in r["cd"]):
            raise ValueError("negative mana/cd for " + sid)
        if r["target"] not in ("unit", "point", "self", "aura", "passive", "toggle", "line", "cone"):
            raise ValueError("unknown target for " + sid)
    return result


def write_json(data):
    text = json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
    OUT.write_bytes(text.replace("\r\n", "\n").encode("utf-8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true")
    mode.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = build()
    stale = not OUT.exists() or json.loads(OUT.read_text("utf-8")) != data
    if stale and not args.write:
        parser.exit(1, "skill_behavior.json is stale; run with --write\n")
    if stale:
        write_json(data)
    fb_m = sum(1 for r in data.values() if r["mana_source"] == "fallback")
    fb_c = sum(1 for r in data.values() if r["cd_source"] == "fallback")
    print("技能规则  %d 条（112 英雄 × 4 技能），对象字段补齐：耗蓝 %d / 冷却 %d 条兜底" % (
        len(data), fb_m, fb_c))


if __name__ == "__main__":
    main()
