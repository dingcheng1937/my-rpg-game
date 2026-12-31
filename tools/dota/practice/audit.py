"""Cross-check all 112 HeroLab heroes & 448 learn slots against 6.83d reference JSONs.

Runs offline without requiring Warcraft III or YDWE installed.
Usage:
    python tools/dota/practice/audit.py
    python tools/dota/practice/audit.py --strict
"""
import argparse
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[3]
ROSTER_GD = ROOT / "scenes/hero_lab/roster_data.gd"
UNITS_JSON = ROOT / "data/dota/reference/6.83d/units.json"
ABILITIES_JSON = ROOT / "data/dota/reference/6.83d/abilities.json"
CATALOG_JSON = ROOT / "data/dota/catalog/hero-skills-683d.json"
DIFFS_JSON = Path(__file__).resolve().parent / "known_diffs.json"

HERO_FIELDS = (
    "ustr", "uagi", "uint", "ustp", "uagp", "uinp", "udef", "umvs",
    "uhpr", "umpr", "uhpm", "umpm", "ua1b", "ua1d", "ua1s", "ua1r",
    "ua1c", "ucpt", "ucbs", "udp1", "ubs1",
)
# Same learn->command mapping as catalog.py
COMMANDS = {"A21L": "A21N", "A2AI": "A0AR", "A2VO": "A2UM", "A08E": "A08C", "A2UO": "AHfa"}


def parse_roster_gd(path: Path) -> dict:
    """Parse scenes/hero_lab/roster_data.gd into a Python dict."""
    text = path.read_text(encoding="utf-8")
    m = re.search(r"const HEROES := (\{.*\})\s*$", text, re.S)
    if not m:
        raise ValueError(f"Could not locate HEROES dict in {path}")
    body = m.group(1)
    # Remove trailing commas before } or ] so strict JSON parses cleanly.
    body = re.sub(r",(\s*[\]}])", r"\1", body)
    return json.loads(body)


def approx(a, b, tol=1e-4) -> bool:
    return abs(float(a) - float(b)) <= tol


def audit(strict: bool = False) -> tuple[list[str], dict]:
    heroes = parse_roster_gd(ROSTER_GD)
    units = json.loads(UNITS_JSON.read_text(encoding="utf-8"))
    abilities = json.loads(ABILITIES_JSON.read_text(encoding="utf-8"))
    catalog = json.loads(CATALOG_JSON.read_text(encoding="utf-8"))
    known = json.loads(DIFFS_JSON.read_text(encoding="utf-8")).get("roster_overrides", {})

    issues = []
    stats_checked = 0
    skills_checked = 0
    overrides_checked = 0

    if len(heroes) != 112:
        issues.append(f"Expected 112 heroes in roster_data.gd, found {len(heroes)}")

    catalog_by_code = {h["code"]: h for h in catalog.get("heroes", [])} if isinstance(catalog, dict) and "heroes" in catalog else {}

    for code, hero in heroes.items():
        if code not in units:
            issues.append(f"{code}: missing from reference/6.83d/units.json")
            continue
        unit = units[code]
        hstats = hero["stats"]

        # 1. Verify every explicit numeric unit override in 6.83d units.json
        for field in HERO_FIELDS:
            if field in unit and isinstance(unit[field], (int, float)):
                stats_checked += 1
                if not approx(hstats[field], unit[field]):
                    key = f"{code}:{field}"
                    if key not in known:
                        issues.append(f"{key}: roster={hstats[field]} vs ref={unit[field]}")

        # 2. Verify learn slot count & order
        skills = hero["skills"]
        if len(skills) != 4:
            issues.append(f"{code}: expected 4 skills, got {len(skills)}")
            continue
        if code in catalog_by_code:
            cat_ids = [s["id"] for s in catalog_by_code[code].get("skills", [])]
            ros_ids = [s["id"] for s in skills]
            if cat_ids and cat_ids != ros_ids:
                issues.append(f"{code}: skill order mismatch roster={ros_ids} vs catalog={cat_ids}")

        # 3. Verify every skill's explicit overrides in reference/6.83d/abilities.json
        for slot_i, sk in enumerate(skills):
            skills_checked += 1
            raw_id = sk["id"]
            cmd_id = sk.get("command", raw_id)
            expected_cmd = COMMANDS.get(raw_id, raw_id)
            if cmd_id != expected_cmd:
                issues.append(f"{code} {raw_id}: command={cmd_id} vs expected={expected_cmd}")
            if raw_id not in abilities:
                issues.append(f"{code} {raw_id}: missing from abilities.json")
                continue
            if cmd_id not in abilities:
                issues.append(f"{code} {cmd_id}: command missing from abilities.json")
                continue

            learn = abilities[raw_id]
            spell = abilities[cmd_id]

            # Check level count
            expected_levels = int(learn.get("alev", {}).get("0", 3 if slot_i == 3 else 4))
            if len(sk["mp"]) != expected_levels or len(sk["cd"]) != expected_levels or len(sk["reach"]) != expected_levels:
                issues.append(
                    f"{code} {raw_id}: level array lengths mp={len(sk['mp'])} cd={len(sk['cd'])} "
                    f"reach={len(sk['reach'])} vs alev={expected_levels}"
                )

            # Check min_level and step overrides
            if "arlv" in learn and "0" in learn["arlv"]:
                overrides_checked += 1
                if int(sk["min_level"]) != int(learn["arlv"]["0"]):
                    issues.append(f"{code} {raw_id}: min_level={sk['min_level']} vs arlv={learn['arlv']['0']}")
            if "alsk" in learn and "0" in learn["alsk"]:
                overrides_checked += 1
                if int(sk["step"]) != int(learn["alsk"]["0"]):
                    issues.append(f"{code} {raw_id}: step={sk['step']} vs alsk={learn['alsk']['0']}")

            # Check explicit per-level overrides for mp (amcs), cd (acdn), reach (aran)
            for tag, rkey in (("amcs", "mp"), ("acdn", "cd"), ("aran", "reach")):
                per_rank = spell.get(tag, {})
                for rank_str, ref_val in per_rank.items():
                    if not rank_str.isdigit():
                        continue
                    r = int(rank_str)
                    if 1 <= r <= len(sk[rkey]) and isinstance(ref_val, (int, float)):
                        overrides_checked += 1
                        if not approx(sk[rkey][r - 1], ref_val):
                            key = f"{code}:{raw_id}:{rkey}:{r}"
                            if key not in known:
                                issues.append(f"{key}: roster={sk[rkey][r - 1]} vs ref={ref_val}")

            # Sanity check: non-negative costs/cooldowns/reach
            if any(v < 0 for v in sk["mp"] + sk["cd"] + sk["reach"]):
                issues.append(f"{code} {raw_id}: negative value in mp/cd/reach")

    summary = {
        "heroes": len(heroes),
        "skills": skills_checked,
        "unit_overrides_checked": stats_checked,
        "ability_overrides_checked": overrides_checked,
        "known_diffs": len(known),
        "issues": len(issues),
    }
    return issues, summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    issues, summary = audit(args.strict)
    print(
        f"6.83d audit: {summary['heroes']} heroes, {summary['skills']} skills, "
        f"{summary['unit_overrides_checked']} unit fields, "
        f"{summary['ability_overrides_checked']} ability fields checked, "
        f"{summary['issues']} issues"
    )
    for line in issues[:50]:
        print("  FAIL:", line)
    if len(issues) > 50:
        print(f"  ... and {len(issues) - 50} more")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main())
