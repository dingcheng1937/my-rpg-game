extends RefCounted
## Two Dota 1 (6.83d) heroes fighting automatically.
## Stats come from the replica catalog; skill numbers follow 6.83d reference tables.
## Used by replica_demo.tscn (visual) and tests/replica_battle_test.gd (headless).

const Replica = preload("res://scenes/frontline/replica_data.gd")

const HERO_IDS := ["Hjai", "Opgh"]
const HERO_NAMES := {"Hjai": "水晶室女", "Opgh": "斧王"}
const SCALE := 0.48  # 6.83d map units -> demo pixels

# Skill numbers from Dota 1 6.83d: costs/cooldowns/ranges match the extracted
# object table; damage follows the 6.83d hero reference (dotabuilds/dotaone).
const CM_NOVA_DMG := [80.0, 130.0, 180.0, 230.0]
const CM_NOVA_SLOW := [0.30, 0.35, 0.40, 0.45]
const CM_FROST_DPS := 70.0
const CM_AURA := [1.0, 1.5, 2.0, 2.5]
const CM_FIELD_DMG := [105.0, 170.0, 250.0]

const AXE_CALL_ARMOR := 40.0
const AXE_CALL_DUR := [2.0, 2.4, 2.8, 3.2]
const AXE_HUNGER_DPS := [16.0, 24.0, 32.0, 40.0]
const AXE_HELIX_CHANCE := 0.20
const AXE_HELIX_DMG := [75.0, 110.0, 145.0, 180.0]
const AXE_CULL_THRESHOLD := [250.0, 325.0, 400.0]
const AXE_CULL_DMG := [150.0, 250.0, 300.0]

var fighters: Array = []
var events: Array = []
var effects: Array = []
var time := 0.0
var winner := ""
var _roll := RandomNumberGenerator.new()

const ARENA := Rect2(40, 40, 880, 420)


func _ready_like_init() -> void:
	pass


func setup(start_level := 7) -> void:
	time = 0.0
	winner = ""
	events.clear()
	effects.clear()
	_roll.seed = 683
	fighters.clear()
	fighters.append(_make_fighter(0, "Hjai", Vector2(250, 250), start_level,
			[2, 2, 2, 1], 600.0 * SCALE, 1.0))
	fighters.append(_make_fighter(1, "Opgh", Vector2(710, 250), start_level,
			[2, 2, 2, 1], 128.0 * SCALE, 2.0))
	_log("开战：水晶室女 vs 斧王（等级 %d）" % start_level)


func _make_fighter(team: int, code: String, pos: Vector2, level: int,
		ranks: Array, attack_range: float, base_armor: float) -> Dictionary:
	var rec: Dictionary = Replica.hero(code)
	var s: Dictionary = rec.get("stats", {})
	var str_base: float = float(s.get("str", 16))
	var str_gain: float = float(s.get("str_gain", 1.7))
	var agi_base: float = float(s.get("agi", 16))
	var agi_gain: float = float(s.get("agi_gain", 1.6))
	var int_base: float = float(s.get("intel", 16))
	var int_gain: float = float(s.get("intel_gain", 2.9))
	var str_stat := str_base + str_gain * (level - 1)
	var agi_stat := agi_base + agi_gain * (level - 1)
	var int_stat := int_base + int_gain * (level - 1)
	var max_hp := 150.0 + str_stat * 19.0
	var max_mp := int_stat * 13.0
	var atk := float(s.get("attack_base", 17)) + (str_stat if code == "Opgh" else int_stat)
	var skills: Array = []
	for slot in rec.get("skills", []):
		var ab: Dictionary = Replica.ability(slot.id)
		skills.append({
			"id": slot.id, "name": slot.name,
			"mana": _level_value(ab, "mana_cost", slot_index(rec, slot.id) + 1, ranks[slot_index(rec, slot.id)]),
			"cd": _level_value(ab, "cooldown", slot_index(rec, slot.id) + 1, ranks[slot_index(rec, slot.id)]),
			"range": float(_level_value(ab, "range", slot_index(rec, slot.id) + 1, ranks[slot_index(rec, slot.id)])),
			"area": float(_level_value(ab, "area", slot_index(rec, slot.id) + 1, ranks[slot_index(rec, slot.id)])),
		})
	return {
		"team": team, "code": code, "name": HERO_NAMES[code], "level": level,
		"pos": pos, "ranks": ranks.duplicate(), "skills": skills,
		"hp": max_hp, "max_hp": max_hp, "mp": max_mp, "max_mp": max_mp,
		"str": str_stat, "agi": agi_stat, "int": int_stat,
		"armor": base_armor + agi_stat * 0.14, "bonus_armor": 0.0,
		"hp_regen": float(s.get("hp_regen", 0.0)) + str_stat * 0.03,
		"mp_regen": 0.6 + int_stat * 0.04,
		"dmg": atk, "attack_range": attack_range,
		"attack_period": float(s.get("attack_period", 1.7)),
		"speed": float(s.get("speed", 290)) * SCALE,
		"attack_cd": 0.0, "cast_cd": [0.0, 0.0, 0.0, 0.0],
		"stun": 0.0, "slow": 0.0, "slow_left": 0.0,
		"taunt": 0.0, "hunger": 0.0, "hunger_dps": 0.0,
		"frost": 0.0, "frost_dps": 0.0,
		"field_left": 0.0, "field_tick": 0.0, "field_rank": 0,
		"helix_count": 0, "aura": 0.0, "casts": 0, "damage_dealt": 0.0,
	}


static func slot_index(rec: Dictionary, skill_id: String) -> int:
	var slots: Array = rec.get("skills", [])
	for i in slots.size():
		if slots[i].id == skill_id:
			return i
	return 0


static func _level_value(ab: Dictionary, key: String, level: int, rank: int) -> float:
	var table: Dictionary = ab.get("semantic", {}).get(key, {})
	var lv := maxi(1, min(level, 4))
	for k in [str(lv), lv, str(1), 1]:
		if table.has(k):
			var val: Variant = table[k]
			if val is Array and val.size() > 0:
				return float(val[mini(rank - 1, val.size() - 1)])
			if val is int or val is float:
				return float(val)
	return 0.0


func enemy_of(f: Dictionary) -> Dictionary:
	return fighters[1 - int(f.team)]


func step(dt := 1.0 / 60.0) -> void:
	if winner != "": return
	time += dt
	for f in fighters:
		_tick_status(f, dt)
	if winner != "": return
	for f in fighters:
		_take_action(f, dt)
		_check_death()
		if winner != "": return


func _tick_status(f: Dictionary, dt: float) -> void:
	f.cast_cd[0] = maxf(0.0, f.cast_cd[0] - dt)
	f.cast_cd[1] = maxf(0.0, f.cast_cd[1] - dt)
	f.cast_cd[2] = maxf(0.0, f.cast_cd[2] - dt)
	f.cast_cd[3] = maxf(0.0, f.cast_cd[3] - dt)
	f.attack_cd = maxf(0.0, f.attack_cd - dt)
	f.stun = maxf(0.0, f.stun - dt)
	f.taunt = maxf(0.0, f.taunt - dt)
	f.bonus_armor = AXE_CALL_ARMOR if f.taunt > 0.0 else 0.0
	if f.slow_left > 0.0:
		f.slow_left -= dt
		if f.slow_left <= 0.0: f.slow = 0.0
	if f.hunger > 0.0:
		f.hunger -= dt
		_damage(f, f.hunger_dps * dt, "pure", "战斗饥渴", enemy_of(f))
	if f.frost > 0.0:
		f.frost -= dt
		_damage(f, f.frost_dps * dt, "magic", "冰封禁制", enemy_of(f))
	if f.code == "Hjai":
		# Brilliance Aura (own mana regen) and Freezing Field random explosions.
		f.mp_regen = 0.6 + f.int * 0.04 + CM_AURA[int(f.ranks[2]) - 1]
		if f.field_left > 0.0:
			f.field_left -= dt
			f.field_tick -= dt
			var foe := enemy_of(f)
			if f.pos.distance_to(foe.pos) <= 635.0 * SCALE:
				foe.slow = maxf(foe.slow, 0.40)
				foe.slow_left = maxf(foe.slow_left, 0.2)
			if f.field_tick <= 0.0:
				f.field_tick += 0.1
				var ang := _roll.randf() * TAU
				var rad := _roll.randf_range(195.0, 635.0) * SCALE
				var spot: Vector2 = f.pos + Vector2(cos(ang), sin(ang)) * rad
				effects.append({"kind": "field", "pos": spot, "life": 0.25})
				if spot.distance_to(foe.pos) <= 200.0 * SCALE:
					_damage(foe, CM_FIELD_DMG[int(f.ranks[3]) - 1], "magic", "极寒领域", f)
	else:
		f.mp_regen = 0.6 + f.int * 0.04
	f.hp = minf(f.max_hp, f.hp + f.hp_regen * dt)
	f.mp = minf(f.max_mp, f.mp + f.mp_regen * dt)


func _take_action(f: Dictionary, _dt: float) -> void:
	if f.stun > 0.0 or f.field_left > 0.0: return
	var foe := enemy_of(f)
	var dist: float = f.pos.distance_to(foe.pos)
	if f.code == "Hjai":
		if _cast(f, 3, dist <= 635.0 * SCALE, "极寒领域"):
			f.field_left = 4.0
			f.field_tick = 0.1
			effects.append({"kind": "field", "pos": f.pos, "life": 4.0})
			return
		if _cast(f, 1, dist <= 500.0 * SCALE, "冰封禁制"):
			var dur: float = [1.5, 2.0, 2.5, 3.0][int(f.ranks[1]) - 1]
			foe.stun = maxf(foe.stun, dur)
			foe.frost = dur
			foe.frost_dps = CM_FROST_DPS
			foe.hunger = 0.0
			foe.field_left = 0.0
			effects.append({"kind": "frost", "pos": foe.pos, "life": 0.6})
			return
		if _cast(f, 0, dist <= 700.0 * SCALE, "水晶新星"):
			_damage(foe, CM_NOVA_DMG[int(f.ranks[0]) - 1], "magic", "水晶新星", f)
			foe.slow = CM_NOVA_SLOW[int(f.ranks[0]) - 1]
			foe.slow_left = 5.0
			effects.append({"kind": "nova", "pos": foe.pos, "life": 0.5})
			return
		# Kite slightly when Axe gets too close, otherwise close into cast range.
		var desired := 420.0 * SCALE
		if dist < 170.0 * SCALE:
			var away: Vector2 = (f.pos - foe.pos).normalized()
			_move(f, away * f.speed * (1.0 - f.slow) / 60.0)
		elif dist > desired:
			_move(f, (foe.pos - f.pos).normalized() * f.speed * (1.0 - f.slow) / 60.0)
	else:
		var threshold: float = AXE_CULL_THRESHOLD[int(f.ranks[3]) - 1]
		if _cast(f, 3, dist <= 150.0 * SCALE and foe.hp <= threshold, "淘汰之刃"):
			_damage(foe, AXE_CULL_DMG[int(f.ranks[3]) - 1], "pure", "淘汰之刃", f)
			if foe.hp <= 0.0:
				f.cast_cd[3] = 0.0
				_log("斧王用淘汰之刃直接斩杀水晶室女！")
			effects.append({"kind": "cull", "pos": foe.pos, "life": 0.5})
			return
		if _cast(f, 1, dist <= 750.0 * SCALE and foe.hunger <= 0.0, "战斗饥渴"):
			foe.hunger = 10.0
			foe.hunger_dps = AXE_HUNGER_DPS[int(f.ranks[1]) - 1]
			effects.append({"kind": "hunger", "pos": foe.pos, "life": 0.5})
			return
		if _cast(f, 0, dist <= 300.0 * SCALE, "狂战士的怒吼"):
			f.taunt = AXE_CALL_DUR[int(f.ranks[0]) - 1]
			effects.append({"kind": "call", "pos": f.pos, "life": 0.6})
			return
		if dist > f.attack_range:
			_move(f, (foe.pos - f.pos).normalized() * f.speed * (1.0 - f.slow) / 60.0)
	if f.attack_cd <= 0.0 and dist <= f.attack_range + 6.0 and f.stun <= 0.0:
		_attack(f, foe)


func _cast(f: Dictionary, slot: int, cond: bool, label: String) -> bool:
	if not cond or f.cast_cd[slot] > 0.0: return false
	var skill: Dictionary = f.skills[slot]
	if f.mp < skill.mana: return false
	f.mp -= skill.mana
	f.cast_cd[slot] = skill.cd
	f.casts += 1
	_log("%s 施放「%s」" % [f.name, label])
	return true


func _attack(f: Dictionary, foe: Dictionary) -> void:
	f.attack_cd = f.attack_period
	var dmg := _damage(foe, f.dmg, "physical", "普攻", f)
	effects.append({"kind": "hit", "pos": foe.pos, "life": 0.18})
	if f.code == "Opgh":
		f.helix_count += 1
		var need: int = [7, 6, 5, 4][int(f.ranks[2]) - 1]
		if f.helix_count >= need and _roll.randf() < AXE_HELIX_CHANCE * 5.0:
			f.helix_count = 0
			_log("斧王触发「反击螺旋」")
			effects.append({"kind": "helix", "pos": f.pos, "life": 0.4})
			_damage(foe, AXE_HELIX_DMG[int(f.ranks[2]) - 1], "pure", "反击螺旋", f)
	elif foe.code == "Opgh" and foe.taunt <= 0.0:
		foe.helix_count += 1
		var need2: int = [7, 6, 5, 4][int(foe.ranks[2]) - 1]
		if foe.helix_count >= need2 and _roll.randf() < AXE_HELIX_CHANCE * 5.0:
			foe.helix_count = 0
			_log("斧王触发「反击螺旋」")
			effects.append({"kind": "helix", "pos": foe.pos, "life": 0.4})
			_damage(f, AXE_HELIX_DMG[int(foe.ranks[2]) - 1], "pure", "反击螺旋", foe)


func _damage(target: Dictionary, raw: float, kind: String, label: String, source: Dictionary) -> float:
	if target.hp <= 0.0: return 0.0
	var dealt := raw
	if kind == "physical":
		dealt = raw * 100.0 / (100.0 + maxf(-50.0, target.armor + target.bonus_armor) * 6.0)
	elif kind == "magic":
		dealt = raw * 0.75
	target.hp = maxf(0.0, target.hp - dealt)
	source.damage_dealt += dealt
	if label != "普攻" and label != "战斗饥渴" and label != "极寒领域" and label != "冰封禁制":
		_log("%s 的「%s」对 %s 造成 %.0f 点%s伤害" % [source.name, label, target.name, dealt, _kind_name(kind)])
	return dealt


static func _kind_name(kind: String) -> String:
	return {"physical": "物理", "magic": "魔法", "pure": "纯粹"}.get(kind, "")


func _move(f: Dictionary, delta: Vector2) -> void:
	var p: Vector2 = f.pos + delta
	f.pos = Vector2(clampf(p.x, ARENA.position.x + 18, ARENA.end.x - 18),
			clampf(p.y, ARENA.position.y + 18, ARENA.end.y - 18))


func _check_death() -> void:
	for f in fighters:
		if f.hp <= 0.0 and winner == "":
			winner = enemy_of(f).name
			_log("%s 倒下，%s 获胜！" % [f.name, winner])
			effects.append({"kind": "death", "pos": f.pos, "life": 1.2})


func _log(line: String) -> void:
	events.append({"t": time, "text": line})
	if events.size() > 120: events.pop_front()


func expire_effects(dt: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		effects[i].life -= dt
		if effects[i].life <= 0.0: effects.remove_at(i)
