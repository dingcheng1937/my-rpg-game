extends RefCounted
## 读取设计表并转换为有类型的数据。错误保留原表的物理行号、列号和字段名。
const CSV = preload("res://tools/wave_trial/csv_table.gd")
const Assets = preload("res://tools/wave_trial/assets.gd")
const TABLES := {
	"heroes": "id name title sprite_dir scale start_level hp mp dmg speed ias armor regen range hp_lvl mp_lvl dmg_lvl ias_lvl armor_lvl skills skill_levels bolt_speed",
	"skills": "id name icon behavior target cast_range windup power cost cd level_req fx sfx params desc",
	"enemies": "id name threat sprite_mode sprite scale hover hp hp_by_wave dmg speed reach attack_time windup reward armor attack bolt_speed pick_radius center_y bar_lift spacing ability ability_params easy_growth recovery",
	"waves": "index name enemies reinforce hit_scale hard_hp_scale",
	"items": "id name desc price icon mods triggers",
	"boons": "id name desc icon mods triggers",
	"rules": "key value",
}
const OPTIONAL_COLUMNS := ["skill_levels", "easy_growth", "recovery"]
const STATS := ["hp", "mp", "dmg", "ias", "speed", "armor", "regen", "spell", "leech"]
const TRIGGERS := ["on_kill_mana", "on_hit_cdr", "on_hit_slow", "drain", "spell_leech"]
const BUFF_STATS := ["dmg", "ias", "speed", "armor", "regen", "spell", "leech"]
const BEHAVIORS := {
	"line_sweep": ["direction", ["length", "width", "duration"]],
	"area_delayed": ["ground", ["radius", "delay", "stun"]],
	"target_strike": ["enemy", ["delay"]],
	"passive_crit": ["passive", ["mult"]],
	"projectile": ["direction", ["speed", "pierce", "radius"]],
	"self_buff": ["self", ["stat", "amount", "duration"]],
	"heal": ["self", []],
}
const FX := ["wave", "seal", "strike", "projectile", "buff", "heal"]
const SLAM := ["interval", "first", "telegraph", "radius", "dmg"]
const RULES := ["default_hero", "lab_dummy", "clear_levels", "clear_recover", "clear_cd_refund", "slow_ratio"]

var errors: Array[String] = []
var assets := Assets.new()
var headers := {}
var tables := {}


func read(folder: String) -> Dictionary:
	errors.clear()
	tables.clear()
	headers.clear()
	assets = Assets.new()
	for table in TABLES:
		tables[table] = _rows(folder, table)
	if not errors.is_empty(): return {}
	var data := {"HEROES": {}, "SKILLS": {}, "ENEMIES": {}, "WAVES": [], "ITEMS": [], "BOONS": [], "RULES": {}}
	for r in tables.skills:
		data.SKILLS[r.id] = _skill(r)
	for r in tables.heroes:
		data.HEROES[r.id] = _hero(r, data.SKILLS)
	for r in tables.enemies:
		data.ENEMIES[r.id] = _enemy(r)
	for r in tables.waves:
		data.WAVES.append(_wave(r, data.ENEMIES))
	data.WAVES.sort_custom(func(a, b): return a.index < b.index)
	for i in data.WAVES.size():
		if data.WAVES[i].index != i + 1:
			_error(tables.waves[0], "index", "波次编号必须从 1 开始连续，缺少 %d" % (i + 1))
			break
	for r in tables.items:
		data.ITEMS.append(_modifier(r, true))
	for r in tables.boons:
		data.BOONS.append(_modifier(r, false))
	# 每个波间从未选过的池中抽 3 个，最后一个波间已消耗 wave_count - 2 个。
	if data.WAVES.size() > 1 and data.BOONS.size() < data.WAVES.size() + 1:
		_error(tables.boons[0], "id", "%d 波至少需要 %d 项强化，避免后期无法三选一" % [data.WAVES.size(), data.WAVES.size() + 1])
	data.RULES = _rules(data)
	return data if errors.is_empty() else {}


func _rows(folder: String, table: String) -> Array:
	var parsed := CSV.read_table(folder.path_join(table + ".csv"))
	var header: PackedStringArray = parsed.header
	headers[table] = header
	var head := {"_line": parsed.get("line", 1), "_table": table}
	if parsed.error != "":
		_error(head, "CSV", parsed.error)
		return []
	var expected: PackedStringArray = TABLES[table].split(" ")
	for key in expected:
		if key not in header and key not in OPTIONAL_COLUMNS:
			_error(head, key, "表头缺少列")
	for key in header:
		if key not in expected: _error(head, key, "未知列")
		elif header.count(key) > 1: _error(head, key, "列名重复")
	if parsed.rows.is_empty():
		_error(head, expected[0], "没有数据行")
	var seen := {}
	for r in parsed.rows:
		r._table = table
		if r.has("_extra"): _error(r, header[-1], "列数多于表头，含逗号的文本请加双引号")
		var key: String = expected[0]
		var id: String = r.get(key, "")
		if id.is_empty():
			_error(r, key, "不能为空")
		elif key != "index" and (not id.is_valid_ascii_identifier() or id != id.to_lower() or id.begins_with("_")):
			_error(r, key, "ID 请用小写字母开头，只含小写字母、数字和下划线")
		elif seen.has(id):
			_error(r, key, "重复的 %s，首次出现于第 %d 行" % [id, seen[id]])
		seen[id] = r._line
	return parsed.rows


func _error(r: Dictionary, col: String, reason: String) -> void:
	var idx: int = headers[r._table].find(col) + 1
	errors.append("%s.csv:%d:%d [%s] %s" % [r._table, r._line, maxi(idx, 1), col, reason])


func _text(r: Dictionary, col: String, choices := []) -> String:
	var value: String = r[col]
	if value.is_empty() and "" not in choices: _error(r, col, "不能为空")
	elif not choices.is_empty() and value not in choices:
		_error(r, col, "未知值“%s”，可选 %s" % [value, " / ".join(choices)])
	return value


func _number(r: Dictionary, col: String, raw: String, low := 0.0, high := 1000000.0, whole := false) -> Variant:
	if not CSV.is_number(raw) or (whole and not raw.is_valid_int()):
		_error(r, col, "“%s”应为%s" % [raw, "整数" if whole else "有限数值"])
		return 0
	var value := raw.to_float()
	if value < low or value > high:
		_error(r, col, "“%s”超出范围 %s 至 %s" % [raw, low, high])
		return 0
	if whole: return raw.to_int()
	return value


func _num(r: Dictionary, col: String, low := 0.0, high := 1000000.0) -> float:
	return float(_number(r, col, r[col], low, high))


func _int(r: Dictionary, col: String, low := 0, high := 1000000) -> int:
	return int(_number(r, col, r[col], low, high, true))


# n = 0 表示由本列确定等级数。其他列要么单值广播，要么与等级数一一对应。
func _series(r: Dictionary, col: String, raw: String, n: int, whole := false, low := 0.0, high := 1000000.0) -> Array:
	var values := []
	for part in CSV.split_list(raw):
		values.append(_number(r, col, part, low, high, whole))
	if values.is_empty():
		_error(r, col, "数值列表不能为空")
		values.append(0)
	if n > 0:
		if values.size() != 1 and values.size() != n:
			_error(r, col, "需要单值或 %d 个用 | 分隔的数值，实际为 %d 个" % [n, values.size()])
		while values.size() < n: values.append(values[0])
	return values


func _kv(r: Dictionary, col: String, allowed: Array, required := false) -> Dictionary:
	var pairs := CSV.split_kv(r[col])
	if pairs.has("_error"):
		_error(r, col, pairs._error)
		return {}
	for key in pairs.keys():
		if key not in allowed:
			_error(r, col, "未知参数 " + key)
			pairs.erase(key)
	if required:
		for key in allowed:
			if key not in pairs: _error(r, col, "缺少参数 " + key)
	return pairs


func _textures(r: Dictionary, col: String, mode: String, prefix: String, suffix := "") -> Dictionary:
	var path := _text(r, col)
	if mode == "icon": path = prefix + path + ".png"
	if not path.begins_with(prefix) or not path.ends_with(suffix):
		_error(r, col, "路径应在 %s 下%s" % [prefix, "，以 " + suffix + " 结尾" if suffix else ""])
		return {}
	var report := assets.describe(path, mode)
	for problem in report.problems: _error(r, col, problem)
	return report.tex


func _icon(r: Dictionary) -> Variant:
	return _textures(r, "icon", "icon", Assets.ICON_DIR).get("icon")


func _sound(r: Dictionary) -> Variant:
	if r.sfx.is_empty(): return null
	var path: String = Assets.SOUND_DIR + r.sfx + ".wav"
	if not assets.exists(path): _error(r, "sfx", "找不到音效 " + path)
	return StringName("res://" + path)


func _skill(r: Dictionary) -> Dictionary:
	var behavior := _text(r, "behavior", BEHAVIORS.keys())
	var definition: Array = BEHAVIORS.get(behavior, [r.target, []])
	var target := _text(r, "target", [definition[0]])
	var passive := target == "passive"
	var power := _series(r, "power", r.power, 0, true, 0, 100 if passive else 1000000)
	var n := power.size()
	var levels := _series(r, "level_req", r.level_req if r.level_req else "1", n, true, 1)
	for i in range(1, levels.size()):
		if levels[i] < levels[i - 1]:
			_error(r, "level_req", "等级门槛应按非递减顺序填写")
			break
	var params := _kv(r, "params", definition[1], true) if behavior in BEHAVIORS else {}
	for key in params:
		match key:
			"stat":
				if params[key] not in BUFF_STATS: _error(r, "params", "增益属性可选 " + " / ".join(BUFF_STATS))
			"pierce": params[key] = _series(r, "params", params[key], n, true)
			"delay", "stun": params[key] = _series(r, "params", params[key], n)
			"mult": params[key] = _series(r, "params", params[key], n, false, 1)
			_: params[key] = _series(r, "params", params[key], n, false, 0.001)
	var desc := _text(r, "desc")
	var remainder := desc
	for key in ["power", "cost", "cd"] + params.keys():
		remainder = remainder.replace("{" + key + "}", "")
	if remainder.contains("{") or remainder.contains("}"):
		_error(r, "desc", "含有未知或未闭合的占位符，请检查 power、cost、cd 和 params 中的键")
	var skill := {
		"name": _text(r, "name"), "icon": _icon(r), "behavior": behavior, "target": target,
		"cast_range": _num(r, "cast_range"), "windup": _num(r, "windup"),
		"power": power, "level_req": levels,
		"cost": _series(r, "cost", r.cost, n, true), "cd": _series(r, "cd", r.cd, n),
		"params": params, "desc": desc, "fx": _text(r, "fx", [""] if passive else FX), "sfx": _sound(r),
	}
	if passive and (skill.cost.max() > 0 or skill.cd.max() > 0 or skill.windup > 0 or skill.sfx != null):
		_error(r, "target", "被动技能的耗蓝、冷却和前摇应为 0，音效留空")
	if behavior in BEHAVIORS and target in ["ground", "enemy", "direction"] and behavior != "line_sweep" and skill.cast_range <= 0:
		_error(r, "cast_range", "该技能需要正射程")
	return skill


func _hero(r: Dictionary, skills: Dictionary) -> Dictionary:
	var base := {"spell": 1.0, "leech": 0.0}
	for stat in ["hp", "mp", "dmg", "speed", "ias", "range", "armor", "regen"]:
		base[stat] = _num(r, stat, 0.0 if stat in ["armor", "regen"] else 1.0)
	var growth := {}
	for stat in ["hp", "mp", "dmg", "ias", "armor"]:
		growth[stat] = _num(r, stat + "_lvl")
	var start := _int(r, "start_level", 1)
	var ids := Array(CSV.split_list(r.skills))
	var raw: String = r.get("skill_levels", "")
	var levels := _series(r, "skill_levels", raw if raw else "1", 4, true, 1)
	if ids.size() != 4: _error(r, "skills", "必须按 Q/W/E/R 顺序填写 4 个技能 ID")
	for i in mini(ids.size(), 4):
		var id: String = ids[i]
		if id not in skills:
			_error(r, "skills", "技能不存在 " + id)
		elif levels[i] > skills[id].power.size() or levels[i] < 1:
			_error(r, "skill_levels", "%s 的起始等级越界" % id)
		elif skills[id].level_req[levels[i] - 1] > start:
			_error(r, "skill_levels", "%s 的起始等级超过英雄可学习等级" % id)
	return {
		"name": _text(r, "name"), "title": _text(r, "title"), "start_level": start,
		"scale": _num(r, "scale", 0.01, 32), "bolt_speed": _num(r, "bolt_speed", 1),
		"skills": ids, "skill_levels": levels, "base": base, "growth": growth,
		"tex": _textures(r, "sprite_dir", "hero", Assets.HERO_DIR),
	}


func _enemy(r: Dictionary) -> Dictionary:
	var mode := _text(r, "sprite_mode", ["grid", "boss"])
	var tex := _textures(r, "sprite", "boss", Assets.BOSS_DIR) if mode == "boss" else _textures(r, "sprite", "grid", Assets.GRID_DIR, ".png")
	var attack := _text(r, "attack", ["melee", "ranged"])
	var ability := _text(r, "ability", ["", "slam"])
	var params := _kv(r, "ability_params", SLAM if ability == "slam" else [], true)
	for key in params:
		if key == "dmg": params[key] = _series(r, "ability_params", params[key], 3, false, 0)
		else: params[key] = _number(r, "ability_params", params[key], 0.0 if key == "first" else 0.001)
	var hp := _num(r, "hp", 1)
	var hp_by_wave := _series(r, "hp_by_wave", r.hp_by_wave if r.hp_by_wave else r.hp, tables.waves.size(), false, 1)
	var attack_time := _num(r, "attack_time", 0.001)
	var windup := _num(r, "windup", 0.001)
	var recovery := _num(r, "recovery") if r.get("recovery", "") else attack_time - windup
	if recovery < 0: _error(r, "attack_time", "攻击周期不能小于前摇")
	return {
		"name": _text(r, "name"), "threat": _int(r, "threat"), "sprite_mode": mode, "tex": tex,
		"scale": _num(r, "scale", 0.01, 32), "hover": _num(r, "hover"),
		"hp": hp, "hp_by_wave": hp_by_wave, "dmg": _num(r, "dmg"), "speed": _num(r, "speed", 1),
		"reach": _num(r, "reach", 1), "attack_time": attack_time, "windup": windup, "recovery": recovery,
		"reward": _int(r, "reward"), "armor": _num(r, "armor"), "attack": attack,
		"bolt_speed": _num(r, "bolt_speed", 1) if attack == "ranged" or r.bolt_speed else 0.0,
		"pick_radius": _num(r, "pick_radius", 1), "center_y": _num(r, "center_y"),
		"bar_lift": _num(r, "bar_lift"), "spacing": _num(r, "spacing"),
		"easy_growth": _num(r, "easy_growth") if r.get("easy_growth", "") else 0.13,
		"ability": ability, "ability_params": params,
	}


func _wave(r: Dictionary, enemies: Dictionary) -> Dictionary:
	var ids := Array(CSV.split_list(_text(r, "enemies")))
	for id in ids:
		if id not in enemies: _error(r, "enemies", "敌人不存在 " + id)
	return {
		"index": _int(r, "index", 1), "name": _text(r, "name"), "enemies": ids,
		"reinforce": _num(r, "reinforce", 0.001), "hit_scale": _num(r, "hit_scale", 0.001),
		"hard_hp_scale": _num(r, "hard_hp_scale", 0.001),
	}


func _modifier(r: Dictionary, item: bool) -> Dictionary:
	var entry := {"id": r.id, "name": _text(r, "name"), "desc": _text(r, "desc"), "icon": _icon(r)}
	if item: entry.price = _int(r, "price")
	for col in ["mods", "triggers"]:
		var pairs := _kv(r, col, STATS if col == "mods" else TRIGGERS)
		for key in pairs:
			pairs[key] = _number(r, col, pairs[key])
		entry[col] = pairs
	if entry.mods.is_empty() and entry.triggers.is_empty():
		_error(r, "mods", "mods 和 triggers 至少填一项")
	return entry


func _rules(data: Dictionary) -> Dictionary:
	var rules := {}
	for r in tables.rules:
		match r.key:
			"default_hero":
				rules[r.key] = _text(r, "value", data.HEROES.keys())
			"lab_dummy":
				rules[r.key] = _text(r, "value", data.ENEMIES.keys())
			"clear_levels":
				rules[r.key] = _int(r, "value")
			"clear_recover", "slow_ratio":
				rules[r.key] = _num(r, "value", 0, 1)
			"clear_cd_refund":
				rules[r.key] = _num(r, "value")
			_:
				_error(r, "key", "未知规则 " + r.key)
	for key in RULES:
		if key not in rules: _error(tables.rules[0], "key", "缺少规则 " + key)
	return rules
