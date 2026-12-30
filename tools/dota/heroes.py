"""Edit data/dota/game/heroes.json, then run python tools/dota/heroes.py --write.
Use --check to validate the records and detect outdated hero_data.gd.

Distances and movement speeds in JSON use world units, times use seconds and
fractions use 0..1. The separately maintained map reference is never an input.
"""

import argparse
import json
import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data/dota/game/heroes.json"
OUTPUT = ROOT / "scenes/frontline/hero_data.gd"

# Mechanics are implemented by battle.gd. Reject misspelled or unsupported
# properties instead of silently generating a book that can't cast a skill.
# Register additional heroes here (with their cast-to-rank mapping and skill
# behaviors) as their battle.gd implementations are added on this branch.
BASE_HEROES = {
    "ninja_mage": ([0, 1, 2, 3], ["line_sweep", "area_delayed", "embers", "target_strike"]),
    "wind_hunter": ([0, 0, 0, 3], ["gale", "plumes", "shred", "nova"]),
}
LAYOUT = dict(BASE_HEROES)
TARGETS = {
    "line_sweep": "direction", "area_delayed": "ground", "embers": "passive",
    "target_strike": "enemy", "gale": "facing", "plumes": "passive",
    "shred": "passive", "nova": "self",
}
EXTRAS = {
    "line_sweep": "reach radius end_radius projectile_speed",
    "area_delayed": "reach radius delay stun",
    "embers": "reach radius duration max_stacks speed_bonus",
    "target_strike": "reach radius delay scepter_reach scepter_cost",
    "gale": "radius slots slot_desc",
    "plumes": "limits per_creep per_kill damage death_loss",
    "shred": "radius reduction",
    "nova": "reach projectile_speed inner outer debuff_radius debuff_time move_factor damage_factor per_blade",
}
STATS = (
    "primary str agi intel str_gain agi_gain intel_gain hp mp dmg armor ias regen hp_regen "
    "magic_resist speed turn_rate attack_range projectile_speed attack_period attack_point backswing"
)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def fields(value, keys, path):
    require(isinstance(value, dict), f"{path} must be an object")
    mismatch = set(keys.split()) ^ value.keys()
    require(not mismatch, f"{path} missing or unknown fields: {sorted(mismatch)}")


def number(value, path, *, integer=False, low=0, high=1e9):
    valid_type = type(value) is int or (not integer and type(value) is float)
    require(valid_type and low <= value <= high and math.isfinite(value),
            f"{path} expected {'integer' if integer else 'number'} in [{low}, {high}]")


def series(values, path, count, *, increasing=False, **limits):
    require(isinstance(values, list) and len(values) == count, f"{path} expects {count} entries")
    for i, value in enumerate(values):
        number(value, f"{path}[{i}]", **limits)
        if increasing and i:
            require(value > values[i-1], f"{path} must increase")


def label(value, path):
    require(isinstance(value, str) and value.strip() and value.isprintable(), f"invalid {path}")


def icon(row, path):
    label(row["name"], path + ".name")
    uri = row["icon"]
    label(uri, path + ".icon")
    require(uri.startswith("res://Sprites/") and uri.endswith(".png"), f"{path} invalid icon path")
    png = (ROOT / uri[6:]).resolve()
    require(png.is_relative_to(ROOT / "Sprites") and png.is_file(), f"{path} missing icon {uri}")
    require(uri == "res://" + png.relative_to(ROOT).as_posix(), f"{path} noncanonical icon {uri}")


def validate_stats(stats, path):
    fields(stats, STATS, path)
    require(stats["primary"] in ("agi", "intel"), f"{path}.primary must be agi or intel")
    for key, value in stats.items():
        if key == "primary":
            continue
        number(value, f"{path}.{key}", integer=key in ("str", "agi", "intel"),
               low=-1000 if key == "armor" else 0, high=1 if key == "magic_resist" else 1e9)
    for key in ("hp", "intel", "ias", "speed", "turn_rate", "attack_period", "attack_range", "projectile_speed"):
        require(stats[key] > 0, f"{path}.{key} must be positive")
    require(stats["attack_point"] <= stats["attack_period"], f"{path} attack point after period")


def validate_skill(skill, behavior, count, path):
    keys = "name target behavior icon desc " + EXTRAS[behavior]
    if behavior not in ("plumes", "shred"):
        keys += " windup power cost cd"
    fields(skill, keys, path)
    require(skill["behavior"] == behavior and skill["target"] == TARGETS[behavior],
            f"{path} expects {behavior}/{TARGETS[behavior]}")
    icon(skill, path)
    label(skill["desc"], path + ".desc")
    for key in ("power", "cost", "cd", "stun", "scepter_cost", "inner", "outer",
                "speed_bonus", "limits", "reduction"):
        if key in skill:
            series(skill[key], f"{path}.{key}", count, integer=key not in ("cd", "stun", "speed_bonus"),
                   increasing=key == "limits", high=1 if key == "speed_bonus" else 1e9)
    for key in ("duration", "delay", "debuff_time", "debuff_radius", "reach", "radius",
                "windup", "end_radius", "projectile_speed", "scepter_reach"):
        if key in skill:
            number(skill[key], f"{path}.{key}")
            may_be_zero = behavior == "embers" or (key == "radius" and behavior == "target_strike")
            require(may_be_zero or skill[key] > 0, f"{path}.{key} must be positive")
    for key in ("max_stacks", "per_blade", "per_creep", "per_kill", "damage"):
        if key in skill:
            number(skill[key], f"{path}.{key}", integer=True, low=1)
    for key in ("death_loss", "move_factor", "damage_factor"):
        if key in skill:
            number(skill[key], f"{path}.{key}", high=1)
    if behavior == "embers":
        require(not any(skill["cost"] + skill["cd"]) and skill["duration"] > 0
                and skill["reach"] == skill["radius"] == skill["windup"] == 0, f"{path} invalid passive")
    elif behavior == "area_delayed":
        require(all(a <= b for a, b in zip(skill["stun"], skill["stun"][1:])),
                f"{path}.stun must not decrease")
    elif behavior == "nova":
        require(all(0 < a <= b for a, b in zip(skill["inner"], skill["outer"])), f"{path} invalid radii")
    elif behavior == "gale":
        label(skill["slot_desc"], path + ".slot_desc")
        slots = skill["slots"]
        require(isinstance(slots, list) and len(slots) == 3, f"{path} expects three cast slots")
        for i, slot in enumerate(slots):
            fields(slot, "name reach icon spell_id", f"{path}.slots[{i}]")
            require(isinstance(slot["spell_id"], str) and len(slot["spell_id"]) == 4, "invalid spell ID")
            icon(slot, f"{path}.slots[{i}]")
        series([s["reach"] for s in slots], path + ".slots.reach", 3, low=1, increasing=True)


def validate(data):
    fields(data, "schema_version scale levels heroes", "root")
    number(data["schema_version"], "schema_version", integer=True, low=1, high=1)
    number(data["scale"], "scale", low=1e-6)
    fields(data["levels"], "basic ultimate", "levels")
    for key, count in (("basic", 4), ("ultimate", 3)):
        series(data["levels"][key], "levels." + key, count, increasing=True, integer=True, low=1, high=25)
    if not isinstance(data["heroes"], dict) or not set(BASE_HEROES) <= data["heroes"].keys():
        raise ValueError("heroes must include the baseline roster " + ", ".join(BASE_HEROES))
    if not set(data["heroes"]) <= set(LAYOUT):
        unknown = sorted(set(data["heroes"]) - set(LAYOUT))
        raise ValueError("unregistered hero layout: " + ", ".join(unknown))
    for name, (groups, behaviors) in LAYOUT.items():
        hero = data["heroes"].get(name)
        if hero is None:
            continue
        require(len(behaviors) == 4 and set(behaviors) <= set(TARGETS), f"{name} unsupported behaviors")
        fields(hero, "stats slot_groups skills", name)
        validate_stats(hero["stats"], name + ".stats")
        series(hero["slot_groups"], name + ".slot_groups", 4, integer=True, high=3)
        require(hero["slot_groups"] == groups, f"{name} invalid cast-to-rank mapping")
        require(isinstance(hero["skills"], list) and len(hero["skills"]) == 4, f"{name} expects four skills")
        for i, behavior in enumerate(behaviors):
            validate_skill(hero["skills"][i], behavior, 3 if i == 3 else 4, f"{name}.skills[{i}]")


def gd(value):
    return json.dumps(value, ensure_ascii=False, allow_nan=False)


def scaled(value):
    return f"{float(value)} * SCALE"


def description(skill, **values):
    text = skill["desc"]
    for key, value in {**skill, **values}.items():
        if type(value) in (int, float):
            value = f"{value:g}"
        if isinstance(value, str):
            text = text.replace("{" + key + "}", value)
    require("{" not in text and "}" not in text, f"unknown description field in {skill['name']}")
    return text


def record(skill, *, reach=None, radius=None, **values):
    parts = [f'"name": {gd(skill["name"])}', f'"icon": preload({gd(skill["icon"])})']
    if "power" in skill:
        for key in ("target", "behavior", "windup", "power", "cost", "cd"):
            parts.append(f"{gd(key)}: {gd(skill[key])}")
        parts.append('"reach": ' + (reach or scaled(skill["reach"])))
        parts.append('"radius": ' + (radius or scaled(skill["radius"])))
    if "desc" in skill:
        parts.append('"desc": ' + gd(description(skill, **values)))
    return "{" + ", ".join(parts) + "}"


def generate(data):
    heroes = data["heroes"]
    wave, seal, burn, strike = heroes["ninja_mage"]["skills"]
    gale, plumes, aura, nova = heroes["wind_hunter"]["skills"]
    slots = gale["slots"]
    lines = [
        "extends RefCounted",
        "## Generated from data/dota/game/heroes.json by python tools/dota/heroes.py --write.",
        "## Edit the JSON source. Distances marked with SCALE are rendered in arena pixels.",
        "",
    ]

    def const(name, value):
        lines.append(f"const {name} := {gd(value)}")

    const("SCALE", data["scale"])
    const("LEVELS", [data["levels"]["basic"], data["levels"]["ultimate"]])
    const("SLOT_GROUPS", {k: heroes[k]["slot_groups"] for k in LAYOUT})
    lines.append("const HEROES := {")
    for name in LAYOUT:
        lines.append(f"\t{gd(name)}: {gd(heroes[name]['stats'])},")
    lines.extend(["}", ""])
    lines.append(f"const WAVE_TRAVEL := {float(wave['reach'])} / {float(wave['projectile_speed'])}")
    lines.append("const WAVE_END := " + scaled(wave["end_radius"]))
    const("SEAL_DELAY", seal["delay"])
    const("SEAL_STUN", seal["stun"])
    const("BURN_TIME", burn["duration"])
    const("BURN_MAX", burn["max_stacks"])
    const("BURN_SPEED", burn["speed_bonus"])
    const("STRIKE_DELAY", strike["delay"])
    lines.append("const SCEPTER_REACH := " + scaled(strike["scepter_reach"]))
    const("SCEPTER_COST", strike["scepter_cost"])
    lines.extend(["const MAGE := [",
                  "\t" + record(wave) + ",",
                  "\t" + record(seal, stun_min=seal["stun"][0], stun_max=seal["stun"][-1]) + ",",
                  "\t" + record(burn) + ",",
                  "\t" + record(strike) + ",", "]", ""])
    lines.append("const RANGES := [" + ", ".join(scaled(row["reach"]) for row in slots) + "]")
    const("RAZE_IDS", [row["spell_id"] for row in slots])
    const("CHARGE_LIMIT", plumes["limits"])
    const("CHARGE_DAMAGE", plumes["damage"])
    const("CHARGE_ON_KILL", plumes["per_kill"])
    const("CHARGE_ON_CREEP", plumes["per_creep"])
    const("CHARGE_DEATH_LOSS", plumes["death_loss"])
    lines.append("const AURA_RANGE := " + scaled(aura["radius"]))
    const("AURA_REDUCTION", aura["reduction"])
    lines.append("const NOVA_REACH := " + scaled(nova["reach"]))
    lines.append(f"const NOVA_DURATION := {float(nova['reach'])} / {float(nova['projectile_speed'])}")
    lines.append("const NOVA_DEBUFF := " + scaled(nova["debuff_radius"]))
    const("NOVA_INNER", nova["inner"])
    const("NOVA_OUTER", nova["outer"])
    const("NOVA_PER_BLADE", nova["per_blade"])
    const("NOVA_SLOW_TIME", nova["debuff_time"])
    const("NOVA_MOVE_FACTOR", nova["move_factor"])
    const("NOVA_DAMAGE_FACTOR", nova["damage_factor"])
    lines.append("const GALE := " + record(gale, reach="RANGES[0]"))
    const("GALE_DESCRIPTIONS", [description({"desc": gale["slot_desc"], "name": s["name"]},
                                            windup=gale["windup"], reach=s["reach"]) for s in slots])
    loss = plumes["death_loss"]
    lines.append("const PLUMES := " + record(plumes, lost_fraction="一半" if loss == 0.5 else f"{loss*100:g}%"))
    lines.append("const SHRED := " + record(aura, reduction=" / ".join(map(str, aura["reduction"]))))
    lines.append("const HUNTER := [")
    for slot in slots:
        lines.append("\t" + record(slot) + ",")
    damage = nova["damage_factor"]
    lines.append("\t" + record(nova, reach="NOVA_REACH", radius="NOVA_REACH",
                              slow_percent=(1-nova["move_factor"])*100,
                              attack_change="减半" if damage == 0.5 else f"降低 {(1-damage)*100:g}%") + ",")
    lines.append("]")
    # Generic registry for every hero registered in LAYOUT. Battle-specific
    # casting still uses the named constants above until more heroes ship.
    lines.append("const CATALOG := {")
    for name in LAYOUT:
        if name in heroes:
            row = heroes[name]
            lines.append(f"\t{gd(name)}: {{\"stats\": {gd(row['stats'])}, "
                         f"\"slot_groups\": {gd(row['slot_groups'])}, "
                         f"\"skills\": {gd(row['skills'])}}},")
    lines.append("}")
    return ("\n".join(lines) + "\n").encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true", help="Check source and generated Godot constants")
    mode.add_argument("--write", action="store_true", help="Regenerate the Godot constants after validation")
    args = parser.parse_args()
    try:
        data = json.loads(SOURCE.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_keys)
        validate(data)
        result = generate(data)
        stale = not OUTPUT.exists() or OUTPUT.read_bytes() != result
        if args.check and stale:
            raise ValueError(f"{OUTPUT.name} is stale. Run python tools/dota/heroes.py --write")
        if args.write and stale:
            require(OUTPUT.resolve().is_relative_to(ROOT), "generated file must stay in the project")
            OUTPUT.write_bytes(result)
    except (ValueError, OSError, RecursionError) as error:
        print(f"heroes: {error}", file=sys.stderr)
        return 1
    print(f"heroes: 2 heroes, 8 skill groups, {OUTPUT.name} {'written' if stale else 'up to date'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
