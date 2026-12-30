"""Validate lane.json and generate the numeric tables used by Frontline.

Edit data/dota/game/lane.json, then run python tools/dota/lane.py --write.
Run with --check to verify the source and generated output without changes.
"""
import argparse
import json
import math
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data/dota/game/lane.json"
OUTPUT = ROOT / "scenes/frontline/lane_data.gd"

# Only names and constraints belong here. Balance values live in lane.json.
CREEP = {
    "hp": "positive_int", "damage": "positive", "reach": "positive", "period": "positive",
    "armor": "number", "gold_min": "count", "gold_max": "count", "xp": "count",
    "hp_growth": "count", "damage_growth": "nonnegative",
}
MULTIPLIERS = {"unarmored": "nonnegative", "hero": "nonnegative", "fortified": "nonnegative"}
CAMP = {
    "hp": "positive_int", "damage": "positive_int", "speed_px": "positive_int",
    "reach_px": "positive_int", "period": "positive", "gold": "count", "xp": "count",
    "respawn_seconds": "positive",
}
WEAPON = {"dice": "positive_int", "sides": "positive_int", "base": "count", "attack_back": "nonnegative"}
HERO_ATTACK = {**WEAPON, "hp_regen": "nonnegative"}
TROOP_ATTACK = {**WEAPON, "point": "positive", "missile": "nonnegative", "hp_regen": "nonnegative", "mp": "count"}
CENTAUR = {
    **WEAPON, "point": "positive", "level": "positive_int", "hp": "positive_int", "mp": "count",
    "hp_regen": "nonnegative", "armor": "number", "speed": "positive", "reach": "positive",
    "acquire": "positive", "period": "positive", "gold": "count", "gold_dice": "positive_int",
    "gold_sides": "positive_int", "xp": "count",
}
SCHEMA = {
    "waves": {
        "period": "positive", "melee_start": "positive_int", "ranged_start": "positive_int",
        "melee_increase_seconds": ["positive_int"], "ranged_increase_seconds": ["positive_int"],
        "siege_every": "positive_int", "upgrade_seconds": "positive", "max_upgrades": "count",
        "speed": "positive",
    },
    "creeps": {kind: CREEP for kind in ("melee", "ranged", "siege")},
    "attack_multipliers": {kind: MULTIPLIERS for kind in ("hero", "melee", "ranged", "siege")},
    "experience": {
        "range": "positive", "total_xp": ["count"], "creep_deny_ratio": "ratio",
        "deny_melee_receiver": "count", "deny_ranged_receiver": "count",
    },
    "income": {"start_gold": "count", "tick_seconds": "positive", "gold_per_tick": "count"},
    "hero_kill": {
        "base_gold": "count", "gold_per_level": "count", "first_blood_gold": "count",
        "nearby_gold": "count", "nearby_gold_per_level": "count", "streak_first": "positive_int",
        "streak_max": "positive_int", "streak_gold_per_step": "count", "early_xp": ["count"],
        "xp_per_level": "count", "xp_offset": "integer", "nearby_xp_per_level": "count",
    },
    "death": {
        "gold_loss_per_level": "count", "respawn_base_seconds": "positive",
        "respawn_seconds_per_level": "nonnegative",
    },
    "buyback": {
        "cooldown_seconds": "positive", "base_gold": "nonnegative", "gold_per_level_squared": "nonnegative",
        "gold_per_minute": "count", "price_step": "positive_int", "price_steps": "positive_int",
        "respawn_penalty_ratio": "ratio",
    },
    "tower": {
        "hp": "positive_int", "damage": "positive_int", "reach": "positive_int", "period": "positive",
        "armor": "number", "deny_ratio": "ratio", "team_gold": "count", "denied_gold": "count",
        "last_hit_base": "count", "last_hit_dice": "positive_int", "last_hit_sides": "positive_int",
    },
    "core": {"hp": "positive_int", "damage": "positive_int", "reach_px": "positive_int", "period": "positive"},
    "camps": "camps",
    "opening": {
        "seed": "count", "day_seconds": "positive", "hero_day": "positive", "hero_night": "positive",
        "creep_day": "positive", "creep_night": "positive", "armor_per_agi": "ratio",
        "soul_speed": "positive", "soul_tick": "positive", "aura_hero": "nonnegative", "aura_unit": "nonnegative",
        "guard_distance": "positive", "return_time": "positive", "aggro_range": "positive",
        "aggro_seconds": "positive", "aggro_cd": "positive", "ninja_mage": HERO_ATTACK,
        "wind_hunter": HERO_ATTACK, "melee": TROOP_ATTACK,
        "ranged": {**TROOP_ATTACK, "unec_point": "positive", "unec_back": "nonnegative"},
        "outrunner": CENTAUR, "khan": CENTAUR,
        "stomp": {key: "positive" for key in ("radius", "windup", "damage", "hero_stun", "unit_stun", "cost", "cooldown")},
    },
    "field": {
        "recall_seconds": "positive", "camp_range_px": "positive", "melee_reach_px": "positive",
        "base_range_px": "positive", "base_hp_rate": "ratio", "base_mp_rate": "ratio",
    },
}


def unique_object(pairs):
    result = {}
    for name, value in pairs:
        if name in result:
            raise ValueError(f"duplicate key {name!r}")
        result[name] = value
    return result


def validate(value, rule=SCHEMA, path="lane"):
    """Return normalized fields in schema order, including explicit float literals."""
    if rule == "camps":
        if not isinstance(value, dict) or not value:
            raise ValueError(f"{path}: expected a non-empty object")
        if not {"slime", "eye"} <= value.keys():
            raise ValueError(f"{path}: baseline camps slime and eye are required")
        return {k: validate(v, CAMP, f"{path}.{k}") for k, v in value.items()}
    if isinstance(rule, dict):
        if not isinstance(value, dict):
            raise ValueError(f"{path}: expected an object")
        if value.keys() != rule.keys():
            raise ValueError(f"{path}: missing {sorted(rule.keys() - value.keys())}, "
                             f"unknown {sorted(value.keys() - rule.keys())}")
        return {k: validate(value[k], sub, f"{path}.{k}") for k, sub in rule.items()}
    if isinstance(rule, list):
        if not isinstance(value, list):
            raise ValueError(f"{path}: expected an array")
        return [validate(v, rule[0], f"{path}[{i}]") for i, v in enumerate(value)]

    # bool is a Python int subclass, but a boolean in GDScript is not a stat.
    if type(value) is int and not -(2**63) <= value < 2**63:
        raise ValueError(f"{path}: integer outside GDScript range")
    if type(value) not in (int, float) or not math.isfinite(value):
        raise ValueError(f"{path}: expected a finite number")
    integer = rule in ("integer", "count", "positive_int")
    if integer and type(value) is not int:
        raise ValueError(f"{path}: expected an integer")
    if rule in ("positive_int", "positive") and value <= 0:
        raise ValueError(f"{path}: must be positive")
    if rule in ("count", "nonnegative") and value < 0:
        raise ValueError(f"{path}: cannot be negative")
    if rule == "ratio" and not 0 <= value <= 1:
        raise ValueError(f"{path}: ratio must be between 0 and 1")
    return value if integer else float(value)


def read_lane(path):
    data = validate(json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_object))
    xp = data["experience"]["total_xp"]
    if len(xp) < 2 or xp[0] != 0:
        raise ValueError("experience.total_xp: need level one at zero and at least one level-up")
    for group, key in (("experience", "total_xp"), ("waves", "melee_increase_seconds"),
                       ("waves", "ranged_increase_seconds")):
        values = data[group][key]
        if any(a >= b for a, b in zip(values, values[1:])):
            raise ValueError(f"{group}.{key}: must increase strictly")
    for kind, row in data["creeps"].items():
        if row["gold_min"] > row["gold_max"]:
            raise ValueError(f"creeps.{kind}: gold_min exceeds gold_max")
    opening = data["opening"]
    if opening["ranged"]["missile"] <= 0 or opening["melee"]["missile"] != 0:
        raise ValueError("opening: only the ranged creep launches a projectile")
    if opening["ranged"]["unec_point"] >= data["creeps"]["ranged"]["period"]:
        raise ValueError("opening.ranged.unec_point must precede the next attack")
    for kind in ("outrunner", "khan", "melee", "ranged"):
        row = opening[kind]
        if row["point"] >= (row if "period" in row else data["creeps"][kind])["period"]:
            raise ValueError(f"opening.{kind}: attack point must precede the next attack")
    kill = data["hero_kill"]
    if kill["streak_first"] > kill["streak_max"]:
        raise ValueError("hero_kill: streak_first exceeds streak_max")
    first_formula_level = len(kill["early_xp"]) + 1
    if first_formula_level <= len(xp) and kill["xp_per_level"] * first_formula_level + kill["xp_offset"] < 0:
        raise ValueError("hero_kill: negative XP after early_xp")
    return data


def render(data):
    # Only validated numeric objects and arrays are emitted as GDScript literals.
    lines = [
        "extends RefCounted",
        "## Generated from data/dota/game/lane.json by python tools/dota/lane.py --write.",
        "## Edit the JSON source and regenerate.",
        "",
        f"const MAX_LEVEL := {len(data['experience']['total_xp'])}",
    ]
    for section, fields in data.items():
        literal = json.dumps(fields, indent="\t", allow_nan=False)
        lines.append(f"const {section.upper()} := {literal}")
    return ("\n".join(lines) + "\n").encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true", help="check data and generated file without writing")
    mode.add_argument("--write", action="store_true", help="regenerate lane_data.gd")
    args = parser.parse_args()
    try:
        expected = render(read_lane(SOURCE))
        if not OUTPUT.is_file() or OUTPUT.read_bytes() != expected:
            if args.check:
                parser.exit(1, "lane_data.gd missing or stale. Run python tools/dota/lane.py --write\n")
            if not OUTPUT.resolve().is_relative_to(ROOT):
                raise ValueError("generated file must stay in the project")
            OUTPUT.write_bytes(expected)
        print("Lane data valid and synchronized.")
    except (OSError, ValueError, RecursionError) as error:
        parser.exit(1, f"lane.json: {error}\n")


if __name__ == "__main__":
    main()
