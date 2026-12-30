extends RefCounted
## One set of adventure modifiers. Keep Hunt's static skill and item rows intact.
const Csv = preload("res://tools/wave_trial/csv_table.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const Items = preload("res://scenes/hunt/items.gd")
const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const HEROES := ["mage", "vanguard", "ranger"]
const COLUMNS := {
	"heroes": ["id", "hp_bonus", "attack_bonus"],
	"enemies": ["id", "hp_scale", "damage_scale"],
	"skills": ["id", "name", "mana_scale"],
	"items": ["id", "name", "hp_bonus", "attack_bonus"],
}
const LIMITS := {"hp_bonus":10000, "attack_bonus":1000, "hp_scale":100, "damage_scale":100, "mana_scale":10}
var _tables := {"heroes":{}, "enemies":{}, "skills":{}, "items":{}}


func read_tables(folder := "") -> PackedStringArray:
	if folder.is_empty():
		var root := "res://" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
		folder = root.path_join("design/adventure")
	var errors := PackedStringArray()
	var next := {}
	for table in COLUMNS:
		var parsed := Csv.read_table(folder.path_join(table + ".csv"))
		next[table] = _validate(table, parsed, errors)
	# A typo during a reload must not leave a mix of old and new values.
	if errors.is_empty(): _tables = next
	return errors


func _validate(table: String, parsed: Dictionary, errors: PackedStringArray) -> Dictionary:
	var file := table + ".csv"
	if not parsed.error.is_empty():
		errors.append("%s:%d %s" % [file, parsed.get("line", 1), parsed.error])
		return {}
	if parsed.header != PackedStringArray(COLUMNS[table]):
		errors.append("%s:%d 表头应为 %s" % [file, parsed.line, ",".join(COLUMNS[table])])
		return {}
	var rows := {}
	for row: Dictionary in parsed.rows:
		var at := "%s:%d" % [file, row._line]
		if row.has("_extra"): errors.append(at + " 列数超过表头")
		var id = row.id
		if table in ["items", "skills"]:
			if not row.id.is_valid_int() or str(int(row.id)) != row.id:
				errors.append(at + " [id] 需要整数编号")
				continue
			id = int(row.id)
			if table == "skills":
				if id < 0 or id >= Book.ALL.size() or Book.ALL[id].target == "passive":
					errors.append(at + " [id] 未知主动技能 " + row.id)
					continue
			elif id not in Items.IDS or id in Items.REFERENCE or Items.scroll(id):
				errors.append(at + " [id] 未知可用物品或卷轴 " + row.id)
				continue
			var title: String = Book.ALL[id].name if table == "skills" else Items.title(id)
			if row.name != title:
				errors.append("%s [name] 编号 %d 应为 %s" % [at, id, title])
		elif (table == "heroes" and id not in HEROES) or (table == "enemies" and id not in Encounters.NAMES):
			errors.append(at + " [id] 未知角色 " + row.id)
			continue
		if rows.has(id):
			errors.append(at + " [id] 编号重复 " + row.id)
			continue
		var values := {}
		for key in COLUMNS[table]:
			if key in ["id", "name"]: continue
			var raw: String = row[key]
			var value := raw.to_float()
			if not Csv.is_number(raw) or value < 0 or value > LIMITS[key] or (key == "hp_scale" and value == 0):
				var low := "大于 0" if key == "hp_scale" else "不小于 0"
				errors.append("%s [%s] 需要%s且不超过 %d 的数值" % [at, key, low, LIMITS[key]])
			else:
				values[key] = value
		rows[id] = values
	if table in ["heroes", "enemies"]:
		for id in (HEROES if table == "heroes" else Encounters.NAMES.keys()):
			if not rows.has(id): errors.append("%s [id] 缺少 %s" % [file, id])
	return rows


func hero_base(index: int, original: Dictionary) -> Dictionary:
	var result := original.duplicate()
	var bonus: Dictionary = _tables.heroes.get(HEROES[index], {})
	result.hp += bonus.get("hp_bonus", 0)
	result.dmg += bonus.get("attack_bonus", 0)
	return result


func apply_items(stats: Dictionary, equipped: Array) -> void:
	for id in equipped:
		if not _tables.items.has(id): continue
		stats.max_hp += _tables.items[id].hp_bonus
		stats.dmg += _tables.items[id].attack_bonus


func item_note(id: int) -> String:
	if not _tables.items.has(id): return ""
	var row: Dictionary = _tables.items[id]
	var parts := PackedStringArray()
	if row.hp_bonus > 0: parts.append("生命 +%s" % str(row.hp_bonus))
	if row.attack_bonus > 0: parts.append("攻击 +%s" % str(row.attack_bonus))
	return "  ·  额外" + "、".join(parts) if not parts.is_empty() else ""


func skill_cost(id: int, base_cost: int) -> int:
	if not _tables.skills.has(id): return base_cost
	return roundi(base_cost * _tables.skills[id].mana_scale)


## Apply once after both the squad's level and the captain's gear are resolved.
func tune_enemy(u: Dictionary) -> void:
	if not _tables.enemies.has(u.kind): return
	var factor: Dictionary = _tables.enemies[u.kind]
	u.max_hp *= factor.hp_scale
	u.hp *= factor.hp_scale
	u.dmg *= factor.damage_scale
	u.spell_power *= factor.damage_scale
