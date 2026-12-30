"""Manage the project's Dota reference data and Godot gameplay tables offline."""
import argparse
import csv
import hashlib
import json
from pathlib import Path

import heroes
import items
import lane
import replica

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/dota"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def path(name):
    target = (DATA / name).resolve()
    require(target.is_relative_to(DATA.resolve()) and not Path(name).is_absolute(),
            f"数据路径越界 {name}")
    return target


def read(name):
    try:
        return json.loads(path(name).read_text("utf-8-sig"), object_pairs_hook=heroes.unique_keys)
    except ValueError as exc:
        raise ValueError(f"{name}  {exc}") from exc


def load_project():
    manifest = read("manifest.json")
    require(manifest["schema_version"] == 1 and manifest["baseline"] == "6.83d", "不支持的基准版本")
    version = manifest["versions"][manifest["baseline"]]
    tables = {key: read(name) for key, name in version["tables"].items()}
    with path(manifest["catalog"]["heroes"]).open(encoding="utf-8-sig", newline="") as f:
        roster = list(csv.DictReader(f))
    return manifest, version, tables, roster


def check_sources(manifest, required):
    records = read(manifest["catalog"]["maps"])["files"]
    by_name = {Path(row["archive_path"]).name: row for row in records}
    require(len(by_name) == len(records), "地图清单文件名重复")
    for version in manifest["versions"].values():
        snapshot = read(version["snapshot"])
        source = by_name[version["map"]]
        require(snapshot.get("file", snapshot.get("release")) == version["map"]
                and source["sha256"] == snapshot["sha256"]
                and source["bytes"] == snapshot.get("bytes", source["bytes"])
                and version.get("revision") == snapshot.get("revision"),
                f"版本与来源不符 {version['map']}")
    copies = [row for row in records if row["local_copy"]]
    checked = 0
    for row in copies:
        f = path(row["local_copy"])
        require(f.is_relative_to(path("sources")) and f.name == Path(row["archive_path"]).name,
                f"来源文件名或目录有误 {f}")
        if not required and not f.exists():
            continue
        require(f.is_file(), f"缺少本地文件 {f}")
        require(f.stat().st_size == row["bytes"] and hashlib.sha256(f.read_bytes()).hexdigest() == row["sha256"],
                f"本地来源校验失败 {f}")
        checked += 1
    print(f"来源  {len(records)} 个登记文件，已核对 {checked}/{len(copies)} 个本地副本")


def check_reference(manifest, version, tables, roster, game_heroes, shop):
    counts = version["counts"]
    for key, table in tables.items():
        require(len(table) == counts[key], f"{key} 数量与清单不符")
    units, abilities = tables["units"], tables["abilities"]
    by_id = {r["6.83d英雄ID"]: r for r in roster}
    require(len(by_id) == len(roster) == counts["heroes"], "英雄索引数量或唯一性有误")
    slots = 0
    for code, row in by_id.items():
        entries = [x for x in units[code]["uhab"] if x not in ("Aamk", "A0NR")]
        require(code in units[row["6.83d酒馆ID"]]["useu"], f"{code} 酒馆归属不符")
        require(entries == row["6.83d技能ID（原顺序）"].split(" / ") and set(entries) <= abilities.keys(),
                f"{code} 技能表缺项或顺序不符")
        slots += len(entries)
    require(slots == counts["skill_slots"], "技能槽数量有误")
    playable = version["playable"]
    require({v["game_id"] for v in playable.values()} == set(game_heroes), "缺少可玩英雄映射")
    for code, binding in playable.items():
        groups = binding["skills"]
        skills = game_heroes[binding["game_id"]]["skills"]
        require({s["behavior"] for s in skills} == set(groups), f"{code} 技能组不符")
        require({v[0] for v in groups.values()} == set(by_id[code]["6.83d技能ID（原顺序）"].split(" / "))
                and all(k in abilities for values in groups.values() for k in values), f"{code} 技能 ID 不符")
    # The inactive A0EZ has the same cooldown. Check the actual trigger order.
    gale = read(version["snapshot"])["gale"]
    ids = playable["Nfir"]["skills"]["gale"]
    razes = game_heroes["wind_hunter"]["skills"][0]["slots"]
    require(ids == gale["spell_ids"] == [slot["spell_id"] for slot in razes], "三段影压的版本映射有误")
    for i, rule in enumerate(tables["recipes"], 1):
        item = shop[rule["shop_index"]]
        require(rule["number"] == i and item["id"] == rule["shop_id"] and item["parts"]
                and rule["type"] in ("craft", "refill", "reference_only"), f"配方 {i} 的成品映射有误")
    files = {*manifest["catalog"].values(), *version["tables"].values(),
             *(v["snapshot"] for v in manifest["versions"].values())}
    require(files == set(manifest["reference_sha256_lf"]), "参考文件清单与摘要不符")
    for name, digest in manifest["reference_sha256_lf"].items():
        content = path(name).read_bytes().replace(b"\r\n", b"\n")
        require(hashlib.sha256(content).hexdigest() == digest, f"参考文件有变动，请核对来源 {name}")
    print(f"基准  {len(units)} 个单位，{len(abilities)} 个技能，{len(tables['items'])} 个物品，"
          f"{len(tables['recipes'])} 条合成规则，{len(roster)} 名英雄，{slots} 个技能槽")


def sync(project, write, sources):
    manifest, version, tables, roster = project
    check_sources(manifest, sources)
    # Produce every file in memory first. Invalid input must not update a subset of the game.
    game = manifest["game"]
    h, s = read(game["heroes"]), read(game["items"])
    heroes.validate(h)
    items.validate(s)
    l = lane.read_lane(path(game["lane"]))
    check_reference(*project, h["heroes"], s["items"])
    outputs = {heroes.OUTPUT: heroes.generate(h), items.OUTPUT: items.generate(s).encode("utf-8"),
               lane.OUTPUT: lane.render(l)}
    changed = []
    for dest, content in outputs.items():
        require(dest.resolve().parent == ROOT / "scenes/frontline", f"生成目录有误 {dest}")
        if not dest.exists() or dest.read_bytes().replace(b"\r\n", b"\n") != content:
            changed.append(dest)
    if changed and not write:
        raise ValueError("待同步 " + ", ".join(d.name for d in changed) + "。请执行 python tools/dota/manage.py build")
    for dest in changed:
        print(f"更新  {dest.relative_to(ROOT)}")
        dest.write_bytes(outputs[dest])
    print(f"对战  {len(h['heroes'])} 名英雄，{len(s['items'])} 件物品，"
          f"{sum(bool(i['parts']) for i in s['items'])} 种合成品，兵线与经济参数已同步")


def find(project, term):
    manifest, version, tables, roster = project
    game = {k: read(manifest["game"][k]) for k in ("heroes", "items")}
    query = term.strip()
    require(query, "请输入名字或编号")
    hits = 0
    for row in roster:
        code = row["6.83d英雄ID"]
        binding = version["playable"].get(code, {})
        groups = binding.get("skills", {})
        codes = {code, row["本地英雄ID"], *row["6.83d技能ID（原顺序）"].split(" / "),
                 *(k for values in groups.values() for k in values)}
        labels = [row["英雄"], row["英文称号（6.83d）"], row["本地技能名（原顺序）"], *binding.get("aliases", [])]
        if binding:
            character = game["heroes"]["heroes"][binding["game_id"]]
            labels += [binding["game_id"], *(s["name"] for s in character["skills"])]
        if query not in codes and not any(query.casefold() in name.casefold() for name in labels):
            continue
        hits += 1
        print(f"{row['英雄']}  {row['英文称号（6.83d）']}  6.83d {code}  中文版 {row['本地英雄ID']}")
        print(f"  地图原序  {row['6.83d技能ID（原顺序）']}")
        if binding:
            print("  " + binding["game_id"] + "  " + "  ".join(
                s["name"] + " " + "/".join(groups[s["behavior"]]) for s in character["skills"]))
    shop = game["items"]["items"]
    for item in shop:
        rules = [r for r in tables["recipes"] if r["shop_id"] == item["id"]]
        labels = [item["name"], item["id"], *item["aliases"], *(r["result"] for r in rules)]
        if query != str(item["index"]) and not any(query.casefold() in x.casefold() for x in labels):
            continue
        hits += 1
        print(f"#{item['index']}  {item['name']}  {item['id']}  {item['price']} 金  {item['desc']}")
        if item["parts"]:
            print("  材料  " + " + ".join(shop[i]["name"] for i in item["parts"]))
        for r in rules:
            print(f"  6.83d #{r['number']}  {r['type']}  {' + '.join(r['inputs'])} → {r['result']}")
    for key in ("units", "abilities", "items"):
        if query in tables[key]:
            hits += 1
            print(key, query, json.dumps(tables[key][query], ensure_ascii=False))
    require(hits, f"未找到 {query}。地图编号区分大小写。")


def main():
    parser = argparse.ArgumentParser(description="管理 my-rpg-game 的 DOTA 数据")
    commands = parser.add_subparsers(dest="action", required=True)
    for name, desc in [("check", "核对版本、索引、对战表与生成文件"), ("build", "校验并更新 Godot 数据脚本")]:
        cmd = commands.add_parser(name, help=desc)
        cmd.add_argument("--sources", action="store_true", help="要求所有本地地图和配套文件均在场并通过校验")
    query = commands.add_parser("find", help="查询英雄、技能、装备、配方或 6.83d 物体 ID")
    query.add_argument("term")
    args = parser.parse_args()
    try:
        project = load_project()
        if args.action == "find":
            find(project, args.term)
        else:
            sync(project, args.action == "build", args.sources)
            replica.sync(args.action == "build")
    except (ValueError, OSError, KeyError, IndexError, TypeError, RecursionError, csv.Error) as exc:
        parser.exit(1, f"数据检查失败  {exc}\n")


if __name__ == "__main__":
    main()
