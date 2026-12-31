"""Build an optional local single-player comparison, never the archived map."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import tempfile
from roster import DATA, builds, require, roster

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / "build/HeroLab-683d"
COMPILER = Path("C:/Windows/Microsoft.NET/Framework/v4.0.30319/csc.exe")
EDITOR = Path("D:/Projects/Warcraft/YDWE1.32.13正式版")
PLAYER = Path("D:/Projects/Warcraft/War3_1.27a/Warcraft III Frozen Throne 1.27a publish/War3.exe")


def scenario(raw):
    require(raw[:4] == b"HM3W", "Expected an unmodified Warcraft III map")
    try:
        import mpyq
    except ImportError as e:
        raise SystemExit("Install mpyq as described in tools/dota/practice/README.md") from e
    return mpyq.MPQArchive(io.BytesIO(raw[512:]), listfile=False)


def read_source():
    manifest = json.loads((DATA / "manifest.json").read_text("utf8"))
    ver = manifest["versions"]["6.83d"]
    source = DATA / "sources/6.83d" / ver["map"]
    snapshot = json.loads((DATA / ver["snapshot"]).read_text("utf8"))
    raw = source.read_bytes()
    require(hashlib.sha256(raw).hexdigest() == snapshot["sha256"], "Unexpected source map")
    archive = scenario(raw)
    require(not archive.read_file("war3map.j"), "The base map already has a compiled script")
    body = archive.read_file("war3map_bak.j").decode("utf8")
    plans = builds()
    return source, snapshot["sha256"], body, order(body, set(plans)), plans


def order(body, ids):
    pairs = re.findall(r"set udg_HeroUnitType\[(\d+)\]='([A-Za-z0-9]{4})'", body)
    sequence = dict(pairs)
    require(len(pairs) == len(sequence) == len(ids) == 112 and set(sequence.values()) == ids,
            "Hero table and script disagree")
    return [sequence[str(i)] for i in range(1, len(ids) + 1)]


def instrument(body):
    # Only add globals, new observers and one activation timer. Keep all the
    # supplied map's regular ability and hero initialization functions intact.
    code = (HERE / "bench.j").read_text("utf8").replace("\n", "\r\n")
    _, globals_and_methods = code.split("globals\r\n", 1)
    fields, methods = globals_and_methods.split("endglobals\r\n", 1)
    main = "function main takes nothing returns nothing"
    init = "    call InitCustomTriggers()"
    for anchor in ["\r\nendglobals", main, init]:
        require(body.count(anchor) == 1, "Unexpected source: " + anchor.strip())
    require("D1Lab" not in body and "D1LAB_" not in body, "Already instrumented")
    return (body.replace("\r\nendglobals", "\r\n" + fields + "endglobals")
                .replace(main, methods + "\r\n" + main)
                .replace(init, init + "\r\n    call TimerStart(CreateTimer(), .5, true, function D1LabChoose)"))


def choose(template, codes, plans, hero, level, manual=False, *, target="H000", gap=450, souls=0, ranks=None, flags=(), items=()):
    require(hero in codes and 1 <= level <= 25, "Invalid practice selection")
    plan = [] if manual else plans[hero][:level]
    if ranks:
        kit, unit = next((list(kit), unit) for code, _, kit, unit, _ in roster() if code == hero)
        kit.append("A0NR" if "A0NR" in unit["uhab"] else "Aamk")
        plan = [k for k, count in zip(kit, ranks) for _ in range(count)]
    for flag in ["staff", "pack", "counter", "immune", "night"]:
        template = template.replace("D1LAB_" + flag.upper(), str(flag in flags).lower())
    calls = "\r\n    ".join(f"call SelectHeroSkill(D1LabHero, '{k}')" for k in plan if k)
    item_calls = "\r\n    ".join(f"call D1LabGiveItem({k})" for k in items if k)
    return (template.replace("D1LAB_SLOT", str(codes.index(hero) + 1))
                    .replace("D1LAB_ID", hero)
                    .replace("D1LAB_TARGET", target)
                    .replace("D1LAB_GAP", str(gap))
                    .replace("D1LAB_SOULS", str(souls))
                    .replace("D1LAB_LEARN", calls)
                    .replace("D1LAB_ITEMS", item_calls)
                    .replace("D1LAB_LEVEL", str(level)).encode("utf8"))


def learn_rules():
    result = {}
    for code, _, kit, unit, spells in roster():
        ranks = []
        for i, (key, spell) in enumerate(zip(kit, spells)):
            minimum = spell.get("arlv", {}).get("0", 6 if i == 3 else 1)
            gap = spell.get("alsk", {}).get("0", 5 if i == 3 else 2)
            cap = spell.get("alev", {}).get("0", 3 if i == 3 else 4)
            ranks.append(f"{key}:{minimum}:{gap}:{cap}")
        stat = next((key for key in unit["uhab"] if key in {"Aamk", "A0NR"}), None)
        ranks.append(stat + ":1:2:10" if stat else "_:0:0:0")
        result[code] = " ".join(ranks)
    return result


def local_config(storm, player, source, digest, codes, plans):
    def quote(value):
        return '@"' + str(value).replace('"', '""') + '"'
    fields = {"Storm": storm.resolve(), "Source": source.resolve(), "Player": player.resolve(), "Expected": digest}
    levels = [quote(" ".join(k or "_" for k in plans[hero])) for hero in codes]
    rules = learn_rules()
    return ("internal static class Local {\n"
            + "".join(f"  public const string {k} = {quote(v)};\n" for k, v in fields.items())
            + "  public static readonly string[] Levels = {" + ",".join(levels) + "};\n"
            + "  public static readonly string[] Skills = {" + ",".join(quote(rules[k]) for k in codes) + "};\n"
            + "  public static readonly string[] Roster = {" + ",".join(map(quote, codes)) + "};\n}\n")


def build(editor, player, check_all=False):
    source, digest, body, codes, plans = read_source()
    storm = editor / "bin/StormLib.dll"
    parser = editor / "compiler/pjass/pjass-latest.exe"
    libraries = editor / "compiler/jass/24"
    template = instrument(body)
    for executable in [storm, parser, COMPILER, player]:
        if not executable.is_file():
            raise FileNotFoundError(executable)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="hero-lab-", dir=ROOT / "build") as temp:
        temp = Path(temp)
        trial = temp / "trial.j"
        trial.write_bytes(template.encode("utf8"))
        config = temp / "Local.cs"
        config.write_text(local_config(storm, player, source, digest, codes, plans), "utf-8-sig")
        bridge = temp / "Reference.exe"
        subprocess.run([COMPILER, "/nologo", "/target:exe", "/platform:x86", "/optimize+",
                        "/out:" + str(bridge), "/resource:" + str(trial) + ",trial",
                        HERE / "Reference.cs", config], check=True)
        cases = [("Nfir", 16, False), ("H004", 6, False),
                 ("H00U", 25, False), ("H00I", 1, True)]
        if check_all:
            cases += [(code, 25, False) for code in codes if (code, 25, False) not in cases]
        scenarios = [(code, level, manual, {}) for code, level, manual in cases]
        scenarios.extend([
            ("Nfir", 16, True, dict(target="Nbbc", gap=700, ranks=[4, 4, 1, 3, 4], souls=36,
                                     flags=["pack", "staff", "immune", "counter", "night"])),
            ("H004", 6, True, dict(target="Ewar", gap=200, ranks=[2, 1, 1, 1, 1], flags=["staff"])),
            ("H00U", 25, True, dict(target="H00I", gap=450, ranks=[7, 7, 7, 4, 0])),
        ])
        for code, level, manual, options in scenarios:
            flags = ["--manual"] if manual else []
            for key, value in options.items():
                if key == "flags":
                    flags.extend("--" + v for v in value)
                elif key == "ranks":
                    flags.append("--skills=" + ",".join(map(str, value)))
                else:
                    flags.append(f"--{key}={value}")
            subprocess.run([bridge, code, str(level), "--build-only", *flags], check=True,
                           stdout=subprocess.DEVNULL)
            copy = scenario((temp / "D1Try.w3x").read_bytes())
            actual = copy.read_file("war3map.j")
            require(actual == choose(template, codes, plans, code, level, manual, **options), "Trial entry mismatch")
            require(copy.read_file("war3map_bak.j") == body.encode("utf8"), "Base changed")
            trial.write_bytes(actual)
            parsed = subprocess.run([parser, libraries / "common.j", libraries / "blizzard.j", trial],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            require(parsed.returncode == 0, f"{code}: {parsed.stdout[-1000:]!r}")
        scratch = temp / "D1Try.w3x"
        for args in [("none", "1"), ("H004", "26"), ("Nfir", "0"), ("H004", "6", "--target=ABCD"),
                     ("H004", "6", "--manual", "--skills=4,0,0,0,0"), ("Nfir", "1", "--souls=1"),
                     ("H00U", "2", "--manual", "--skills=1,0,0,0,1"), ("H004", "3", "--gap=300"),
                     ("H004", "3", "--manual", "--skills=1,1,2,0,0"), ("H004", "1", "--staff", "--staff")]:
            bad = subprocess.run([bridge, *args, "--build-only"], capture_output=True)
            require(bad.returncode == 1, "Invalid selection accepted")
        scratch.write_bytes(b"user map")
        bad = subprocess.run([bridge, "Nfir", "1", "--build-only"], capture_output=True)
        require(bad.returncode == 1 and scratch.read_bytes() == b"user map", "Foreign file overwritten")
        require(hashlib.sha256(source.read_bytes()).hexdigest() == digest, "Original changed")
        bridge.replace(OUT / bridge.name)
    print(f"Verified 112 hero kits and {len(scenarios)} compiled practice maps. Launcher:", OUT / bridge.name)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--editor", type=Path, default=EDITOR)
    p.add_argument("--player", type=Path, default=PLAYER)
    p.add_argument("--all", action="store_true", help="compile and read back every hero selection")
    opts = p.parse_args()
    build(opts.editor, opts.player, opts.all)
