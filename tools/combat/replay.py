"""Replay the project in a fresh local snapshot. Never patch the working tree."""
import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
CASES = [
    "wave_trial/tests/balance", "wave_trial/tests/check",
    "frontline/tests/battle_test", "frontline/tests/first_wave_test",
    "arena_trial/tests/combat_test", "hunt/tests/battle_test",
    "hunt/classic/tests/mechanics", "adventure/tests/playthrough_test",
    "rpg/tests/party_test", "rpg/tests/hunt_party_test", "rpg/tests/journey_route_test",
    "rpg/tests/defense_route_test", "rpg/tests/survival_route_test",
    "rpg/tests/survival_endurance_test",
]
ENTRIES = ("hero_lab/main town/town wave_trial/main frontline/main frontline/first_wave arena_trial/main "
           "hunt/main hunt/classic adventure/main adventure/maps/starfall adventure/maps/dusk "
           "rpg/main rpg/hunt_party rpg/tactics/tactics rpg/tactics/journey "
           "rpg/tactics/defense rpg/survival/survival").split()


def instrument(path):
    # Probe the same boundaries before and after migration, outside the shipped game.
    def inject(m):
        method, params, result, body = m.groups()
        unit = next((v for v in ("v", "victim", "u") if v + ": Dictionary" in params), "hero")
        fields = [f'"{method}"', "clock", "amount" if "amount:" in params else "0"]
        fields.extend(f'{unit}.get("{k}")' for k in
                      ("id", "hp", "mp", "cd", "timer", "stun", "immune", "party_index"))
        # Name the implementation per class so virtual dispatch and parent
        # calls still pass through exactly the original methods.
        key = "_".join(path.parts[-2:]).replace(".", "_")
        wrapped = "_trace_" + key + method
        args = ", ".join(p.split(":")[0].strip() for p in params.split(","))
        signature = m[0].split("\n", 1)[0]
        payload = 'var_to_bytes([' + ",".join(fields) + ']).hex_encode()'
        call = wrapped + "(" + args + ")"
        if result != "void":
            call = "var result := " + call
        lines = [signature, '\tprint("@event ",' + payload + ')', '\t' + call,
                 '\tprint("@result ",' + payload + ')']
        if result != "void":
            lines.append("\treturn result")
        lines.append(signature.replace("func " + method, "func " + wrapped))
        return "\n".join(lines) + body.replace("super(", "super." + method + "(")
    src = path.read_text(encoding="utf-8")
    pattern = (r"^func (_hit|_hurt|_apply_damage|wound|_damage|_take_wound|_release)"
               r"\((.*)\) -> (\w+):((?:\n\t[^\n]*|\n(?=\n))*)")
    path.write_text(re.sub(pattern, inject, src, flags=re.M), encoding="utf-8")


def snapshot(dest, trace):
    dest.mkdir(parents=True)
    for name in ("project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import"):
        shutil.copy2(ROOT / name, dest)
    config = dest / "project.godot"
    config.write_text(config.read_text(encoding="utf-8").replace(
        'config/name="MyRpgGame"', 'config/name="CombatReplay-' + dest.parent.name + '"'),
        encoding="utf-8")
    for name in ("scenes", "scripts", "combat", "autloads", "Audio", "Sprites",
                 "design/adventure", "design/wave_trial", "data", "resources", "tools/wave_trial", "tools/combat", ".godot/imported"):
        if (ROOT / name).exists():
            shutil.copytree(ROOT / name, dest / name, ignore=shutil.ignore_patterns("sources", "__pycache__"))
    for name in ("global_script_class_cache.cfg", "uid_cache.bin"):
        shutil.copy2(ROOT / ".godot" / name, dest / ".godot")
    if trace:
        for path in (dest / "scenes").rglob("*battle.gd"):
            instrument(path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("label")
    parser.add_argument("--godot", default="D:/SOFTWARE/Godot_v4.8-stable_win64_console.exe")
    parser.add_argument("--full", action="store_true", help="Uninstrumented suite and all scene entries")
    parser.add_argument("--compare", type=Path)
    parser.add_argument("--only", nargs="+")
    parser.add_argument("--prune", type=int, default=0,
                        help="Keep only the newest N runs in build/combat after passing")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", args.label):
        parser.error("Use a new alphanumeric label")
    folder = ROOT / "build/combat" / args.label
    project = folder / "project"
    snapshot(project, not args.full)
    cases = ["scenes/" + name + ".gd" for name in CASES]
    if args.full:
        cases += [p.relative_to(project).as_posix() for p in project.glob("scenes/**/tests/*_test.gd")]
        cases += ["scenes/" + name + ".tscn" for name in ENTRIES]
        cases += ["scenes/hunt/classic/tests/" + name + ".gd" for name in
                  ("abilities", "compatibility", "controls", "launch", "sidestep", "survival")]
        cases += ["scenes/wave_trial/tests/data.gd", "scenes/wave_trial/tests/ui.gd"]
        cases += [path.relative_to(project).as_posix() for path in
                  sorted((project / "scenes/hero_lab/tests").glob("test_*.gd"))]
    cases += ["tools/combat/town_test.gd"]
    if (project / "tools/combat/core_test.gd").exists() and args.full:
        cases += ["tools/combat/core_test.gd", "tools/combat/integration_test.gd"]
    cases = list(dict.fromkeys(cases))
    if args.only:
        cases = [c for c in cases if any(x in c for x in args.only)]
    if not cases:
        parser.error("No cases selected")
    expected = json.loads(args.compare.read_text()) if args.compare else {}
    results = {}

    def run(case):
        log = folder / (case.replace("/", "-") + ".log")
        command = [args.godot, "--headless", "--path", str(project), "--log-file", str(log)]
        if case.endswith(".gd"):
            command += ["--script", "res://" + case]
        else:
            command += ["--quit-after", "8", "res://" + case]
        env = dict(os.environ, APPDATA=str(log.with_suffix(".user")))
        Path(env["APPDATA"]).mkdir()
        output = subprocess.run(command, cwd=project, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=600)
        lines = output.stdout.splitlines()
        errors = [s for s in lines if re.match(rb"^(SCRIPT ERROR|ERROR|FATAL):", s)
                  and b"Failed to read the root certificate store" not in s]
        record = []
        for marker in (b"@event ", b"@result "):
            events = [s for s in lines if s.startswith(marker)]
            record.extend([len(events), hashlib.sha256(b"\n".join(events)).hexdigest()])
        ok = not output.returncode and not errors and (not args.compare or expected.get(case) == record)
        print("PASS" if ok else "FAIL", case, record[0], errors[:1], flush=True)
        return case, record, ok

    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        failed = []
        for case, record, ok in pool.map(run, cases):
            results[case] = record
            if not ok:
                failed.append(case)
    (folder / "events.json").write_text(json.dumps(results, indent=2, sort_keys=True) + "\n")
    print(len(results), "cases, failures:", failed)
    if not failed and args.prune > 0:
        runs = sorted(
            [p for p in (ROOT / "build/combat").iterdir() if p.is_dir()],
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        for old in runs[args.prune:]:
            shutil.rmtree(old, ignore_errors=True)
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
