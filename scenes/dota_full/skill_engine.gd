extends RefCounted
## Data-driven executor for all 448 Dota 1 (6.83d) hero skills.
## Reads res://data/dota/replica/skill_behavior.json and applies its ops to the
## simulation through a small callback interface (damage/heal/teleport/spawn/...).

const Catalog = preload("res://scenes/dota_full/catalog.gd")
const SCALE = 0.16  # 6.83d map units -> world pixels (6000 x 6000 -> 960 x 960)

const FRIENDLY_OPS = [
	"heal", "mana", "shield", "invuln", "phys_immune", "stealth", "buff_as", "buff_ms",
	"buff_dmg", "buff_evasion", "team_armor", "team_ms", "team_dmg", "team_phys_immune",
	"team_stealth", "global_heal", "summon", "illusion", "teleport_ally", "tether",
	"shallow_grave", "false_promise", "purge", "rearm", "morph", "web", "time_walk",
	"clone_tempest", "poof", "conversion", "consume", "sacrifice", "stat_steal",
]
const BUFF_STAT_OPS = ["buff_as", "buff_ms", "buff_dmg", "buff_evasion", "armor", "regen", "hp_regen", "mp_regen", "range", "str", "agi", "ms", "as"]

var _expr_cache = {}


static func op_val(ops: Dictionary, key: String, rank: int, default: float = 0.0) -> float:
	if not ops.has(key):
		return default
	var v: Variant = ops[key]
	if v is bool:
		return 1.0 if v else 0.0
	if v is Array:
		if v.is_empty(): return default
		return float(v[mini(maxi(rank, 1) - 1, v.size() - 1)])
	return float(v)


static func as_float(v: Variant, rank: int, default: float = 0.0) -> float:
	if v == null: return default
	if v is Array:
		if v.is_empty(): return default
		return as_float(v[mini(maxi(rank, 1) - 1, v.size() - 1)], rank, default)
	if v is int or v is float: return float(v)
	if v is bool: return 1.0 if v else 0.0
	return default


static func duration_of(rule: Dictionary, ops: Dictionary, rank: int) -> float:
	var d = op_val(ops, "dur", rank, 0.0)
	if d <= 0.0:
		d = op_val(ops, "d", rank, 0.0)
	if d <= 0.0 and rule.has("duration"):
		var dv: Variant = rule.duration
		if dv is Array:
			d = float(dv[mini(maxi(rank, 1) - 1, dv.size() - 1)])
		else:
			d = as_float(dv, rank)
	return d


static func is_friendly_rule(rule: Dictionary) -> bool:
	var ops: Dictionary = rule.get("ops", {})
	if ops.has("dmg") or ops.has("dps") or ops.has("stun") or ops.has("silence") or ops.has("root") or ops.has("hex"):
		# Hybrid spells (Death Pact, Holy Light, Shadow Word) choose side by target.
		var friendly = false
		for k in FRIENDLY_OPS:
			if ops.has(k):
				friendly = true
				break
		return friendly and not (ops.has("dmg") and not ops.has("heal"))
	for k in FRIENDLY_OPS:
		if ops.has(k):
			return true
	return false


static func eval_num(raw: Variant, rank: int, caster: Dictionary, target: Dictionary) -> float:
	if raw == null: return 0.0
	if raw is bool: return 1.0 if raw else 0.0
	if raw is Array:
		if raw.is_empty(): return 0.0
		raw = raw[mini(maxi(rank, 1) - 1, raw.size() - 1)]
	if raw is int or raw is float:
		return float(raw)
	if not (raw is String):
		return 0.0
	var expr_text = str(raw)
	var vars = {
		"maxhp": float(target.get("max_hp", 1.0)),
		"hp": float(target.get("hp", 1.0)),
		"missing_hp": maxf(1.0, float(target.get("max_hp", 1.0)) - float(target.get("hp", 0.0))),
		"manadiff": maxf(1.0, float(target.get("max_mp", 1.0)) - float(target.get("mp", 0.0))),
		"int": float(caster.get("int", 10.0)),
		"str": float(caster.get("str", 10.0)),
		"agi": float(caster.get("agi", 10.0)),
		"attr_diff": absf(float(caster.get("str", 10.0)) - float(caster.get("agi", 10.0))),
		"level": float(caster.get("level", 1)),
	}
	var e = Expression.new()
	var err = e.parse(expr_text, vars.keys())
	if err != OK:
		return 0.0
	var out = e.execute(vars.values())
	if out is float or out is int:
		return float(out)
	return 0.0


static func radius_of(rule: Dictionary, ops: Dictionary, rank: int) -> float:
	var a = op_val(ops, "a", rank, 0.0)
	if a <= 0.0: a = as_float(rule.get("area", 0.0), rank)
	return a * SCALE


static func range_of(rule: Dictionary, ops: Dictionary, rank: int, caster: Dictionary) -> float:
	var r = as_float(rule.get("range", 0.0), rank)
	if r <= 0.0 and ops.has("r"): r = op_val(ops, "r", rank, 0.0)
	r += op_val(ops, "range", rank, 0.0) + as_float(caster.get("bonus_range", 0.0), rank)
	return r * SCALE


func can_cast(sim: Object, caster: Dictionary, slot: int) -> String:
	var skill: Dictionary = caster.get("skills", [])[slot]
	if int(caster.get("ranks", [])[slot]) <= 0:
		return "尚未学习"
	if float(caster.get("cast_cd", [])[slot]) > 0.0:
		return "冷却中"
	var rank = int(caster.get("ranks", [1,0,0,0])[slot])
	var mana_arr = skill.get("mana", [0.0])
	if float(caster.get("mp", 0.0)) < as_float(mana_arr, rank):
		return "魔法不足"
	if float(caster.get("stun", 0.0)) > 0.0 or float(caster.get("sleep", 0.0)) > 0.0 or float(caster.get("hex", 0.0)) > 0.0:
		return "无法行动"
	if float(caster.get("silence", 0.0)) > 0.0 and not skill.get("ignore_silence", false):
		return "被沉默"
	var ops: Dictionary = skill.get("ops", {})
	if ops.has("channel") or skill.get("target") == "self":
		return ""
	return ""


func cast(sim: Object, caster: Dictionary, slot: int, aim: Vector2, target: Dictionary = {}) -> bool:
	var skills: Array = caster.get("skills", [])
	if slot < 0 or slot >= skills.size(): return false
	var rule: Dictionary = skills[slot]
	var rank: int = maxi(1, int(caster.get("ranks", [])[slot]))
	var reason = can_cast(sim, caster, slot)
	if reason != "":
		return false
	var ops: Dictionary = rule.get("ops", {})
	var mana_arr: Array = rule.get("mana", [0.0])
	var cd_arr: Array = rule.get("cd", [0.0])
	caster.mp = maxf(0.0, float(caster.mp) - float(mana_arr[mini(rank - 1, mana_arr.size() - 1)]))
	caster.cast_cd[slot] = float(cd_arr[mini(rank - 1, cd_arr.size() - 1)])
	caster.casts = int(caster.get("casts", 0)) + 1
	var t = str(rule.get("target", "unit"))
	var friendly = is_friendly_rule(rule)
	var rad = radius_of(rule, ops, rank)
	var rng = range_of(rule, ops, rank, caster)
	var targets: Array = []
	var center: Vector2 = caster.pos

	if t == "unit" and not target.is_empty():
		targets.append(target)
		center = target.pos
	elif t == "point":
		center = aim
		targets = sim.units_in_radius(aim, maxf(rad, 40.0 * SCALE), caster.team, friendly)
	elif t == "self":
		center = caster.pos
		if rad > 0.0:
			targets = sim.units_in_radius(caster.pos, rad, caster.team, friendly)
		else:
			targets = [caster]
	elif t == "line" or t == "cone":
		var dir = (aim - caster.pos)
		if dir.length_squared() < 0.01: dir = Vector2.RIGHT
		dir = dir.normalized()
		center = caster.pos + dir * rng
		var w = maxf(rad, 90.0 * SCALE)
		for u in sim.units:
			if int(u.get("hp", 0)) <= 0.0 or int(u.team) == int(caster.team):
				continue
			if friendly != (int(u.team) == int(caster.team)):
				continue
			var rel: Vector2 = u.pos - caster.pos
			var along = rel.dot(dir)
			if along < 0.0 or along > rng: continue
			var cross = absf(rel.x * dir.y - rel.y * dir.x)
			if t == "cone":
				var ang = absf(rel.angle_to(dir))
				if ang > 0.9: continue
			elif cross > w:
				continue
			targets.append(u)
	elif t == "self":
		targets = [caster]

	if ops.has("blink_to") and t == "point":
		sim.teleport(caster, aim)

	# Multi-wave or delayed spells use a queued event in the sim.
	var delay = op_val(ops, "delay", rank, 0.0)
	if delay > 0.0:
		sim.queue_spell(caster, rule, rank, aim, center, delay)
		sim.add_effect("warn", center, maxf(0.35, rad), rule.name)
		_after_cast(sim, caster, rule, ops, rank)
		return true

	_apply_spell(sim, caster, rule, rank, center, targets, friendly)
	_after_cast(sim, caster, rule, ops, rank)
	return true


func _after_cast(sim: Object, caster: Dictionary, rule: Dictionary, ops: Dictionary, rank: int) -> void:
	if ops.has("channel"):
		var cdur = maxf(0.5, duration_of(rule, ops, rank))
		caster.channel_left = cdur
		caster.channel_tick = 0.1
		caster.channel_rule = rule
		caster.channel_aim = caster.pos
		if sim.has_method("record"):
			sim.record("%s 开始引导「%s」" % [caster.name, rule.name])
	if sim.has_method("on_hero_cast"):
		sim.on_hero_cast(caster, rule)


func apply_delayed(sim: Object, caster: Dictionary, rule: Dictionary, rank: int, aim: Vector2, center: Vector2) -> void:
	var ops: Dictionary = rule.get("ops", {})
	var friendly = is_friendly_rule(rule)
	var rad = radius_of(rule, ops, rank)
	var targets = sim.units_in_radius(center, maxf(rad, 40.0 * SCALE), caster.team, friendly)
	_apply_spell(sim, caster, rule, rank, center, targets, friendly)


func _apply_spell(sim: Object, caster: Dictionary, rule: Dictionary, rank: int,
		center: Vector2, targets: Array, friendly: bool) -> void:
	var ops: Dictionary = rule.get("ops", {})
	var target: Dictionary = targets[0] if targets.size() > 0 else caster
	var dur = duration_of(rule, ops, rank)
	var label = str(rule.get("name", "技能"))
	if sim.has_method("record"):
		sim.record("%s 施放「%s」" % [caster.name, label])
	sim.add_effect("spell", center, maxf(28.0, radius_of(rule, ops, rank)), label)

	# Global / team-wide spells
	if ops.has("global_silence"):
		for u in sim.units:
			if int(u.team) != int(caster.team) and u.kind == "hero":
				u.silence = maxf(float(u.silence), op_val(ops, "global_silence", rank))
		return
	if ops.has("global_dmg"):
		var gd = op_val(ops, "global_dmg", rank)
		for u in sim.units:
			if int(u.team) != int(caster.team) and u.kind == "hero":
				sim.damage(caster, u, gd, rule.dtype, label)
		return
	if ops.has("global_heal"):
		for u in sim.units:
			if int(u.team) == int(caster.team) and u.kind == "hero":
				sim.heal(caster, u, op_val(ops, "global_heal", rank), label)
				u.buffs["armor"] = maxf(float(u.buffs.get("armor", 0.0)), op_val(ops, "armor", rank))
				u.buff_left["armor"] = maxf(float(u.buff_left.get("armor", 0.0)), dur)
		return
	if ops.has("global_haunt"):
		for u in sim.units:
			if int(u.team) != int(caster.team) and u.kind == "hero":
				apply_slow(sim, u, op_val(ops, "global_haunt", rank), 7.0)
		for u in sim.units:
			if int(u.team) != int(caster.team) and u.kind == "hero":
				sim.create_illusion(caster, u.pos, 8.0, 0.4, u.code)
		return
	if ops.has("team_armor") or ops.has("team_ms") or ops.has("team_dmg") or ops.has("team_phys_immune") or ops.has("team_stealth"):
		for u in sim.units:
			if int(u.team) == int(caster.team) and u.kind == "hero":
				if ops.has("team_armor"):
					u.buffs["armor"] = op_val(ops, "team_armor", rank)
					u.buff_left["armor"] = maxf(0.0, op_val(ops, "dur", rank, 10.0))
				if ops.has("team_ms"):
					u.buffs["ms"] = op_val(ops, "team_ms", rank)
					u.buff_left["ms"] = maxf(0.0, op_val(ops, "dur", rank, 10.0))
				if ops.has("team_dmg"):
					u.buffs["dmg"] = op_val(ops, "team_dmg", rank) + eval_num(op_val(ops, "team_dmg", rank), rank, caster, target)
					u.buff_left["dmg"] = maxf(0.0, op_val(ops, "dur", rank, 10.0))
				if ops.has("team_phys_immune"):
					u.phys_immune = maxf(u.phys_immune, op_val(ops, "team_phys_immune", rank))
				if ops.has("team_stealth"):
					u.stealth = maxf(u.stealth, dur)
		return
	if ops.has("rearm"):
		for i in range(caster.cast_cd.size()):
			caster.cast_cd[i] = 0.0
		return
	if ops.has("nightfall"):
		sim.night_left = maxf(float(sim.night_left), dur)
		return
	if ops.has("invoke") or ops.has("orb_str") or ops.has("orb_agi") or ops.has("orb_int") or ops.has("orb_dmg") or ops.has("orb_ms"):
		_apply_orbs(caster, ops, rank)
		return
	if ops.has("rearm") or ops.has("time_lapse"):
		if ops.has("time_lapse"):
			caster.hp = minf(caster.max_hp, caster.hp + float(caster.get("hp_snapshot", caster.hp)))
		return
	if ops.has("self_kill"):
		sim.damage(caster, caster, 99999.0, "pure", label)
		_simulate_area(sim, caster, rule, rank, center, sim.units_in_radius(center, radius_of(rule, ops, rank), caster.team, false))
		return
	if ops.has("infest") and not target.is_empty():
		var dmg = eval_num(ops.get("dmg", 150.0), rank, caster, target)
		sim.damage(caster, target, dmg, "magic", label)
		sim.add_effect("spell", target.pos, 120.0, label)
		return

	# Caster-side buffs and transformations
	_apply_self_ops(sim, caster, rule, ops, rank, dur, targets, target)

	# Target-side effects
	var chain = int(op_val(ops, "chain", rank, 1.0))
	for i in range(targets.size()):
		var u: Dictionary = targets[i]
		if int(u.get("hp", 0)) <= 0.0: continue
		_apply_unit_ops(sim, caster, u, rule, ops, rank, dur, friendly)
		if chain > 1 and u.kind == "hero" and i < chain - 1:
			var next_u = sim.nearest_enemy(u.pos, caster.team, 600.0 * SCALE, [u.uid])
			if not next_u.is_empty():
				_apply_unit_ops(sim, caster, next_u, rule, ops, rank, dur, friendly)

	# Extra echoes and secondary waves
	if ops.has("wave") or ops.has("wave2") or ops.has("echo"):
		var extra = int(op_val(ops, "wave", rank, 1.0)) if ops.has("wave") else 1
		if ops.has("echo"):
			var near = sim.units_in_radius(caster.pos, 1000.0 * SCALE, caster.team, false)
			extra = mini(10, near.size())
		for k in range(maxi(1, extra)):
			for u in targets:
				if ops.has("dmg") and int(u.get("hp", 0)) > 0:
					sim.damage(caster, u, eval_num(ops.dmg, rank, caster, u) * 0.6, rule.dtype, label)
		if ops.has("wave2"):
			sim.queue_spell(caster, rule, rank, center, center, 1.0)


func _simulate_area(sim: Object, caster: Dictionary, rule: Dictionary, rank: int, center: Vector2, targets: Array) -> void:
	var ops: Dictionary = rule.get("ops", {})
	for u in targets:
		if int(u.get("hp", 0)) > 0 and ops.has("dmg"):
			sim.damage(caster, u, eval_num(ops.dmg, rank, caster, u), rule.dtype, rule.name)


func _apply_orbs(caster: Dictionary, ops: Dictionary, rank: int) -> void:
	if ops.has("orb_str"): caster.orb_str = int(caster.get("orb_str", 0)) + 1
	if ops.has("orb_agi"): caster.orb_agi = int(caster.get("orb_agi", 0)) + 1
	if ops.has("orb_int"): caster.orb_int = int(caster.get("orb_int", 0)) + 1
	if ops.has("orb_ms"): caster.orb_ms = int(caster.get("orb_ms", 0)) + 1
	if ops.has("orb_dmg"): caster.orb_dmg = int(caster.get("orb_dmg", 0)) + 1


func _apply_self_ops(sim: Object, caster: Dictionary, rule: Dictionary, ops: Dictionary, rank: int, dur: float, targets: Array, target: Dictionary) -> void:
	var label = str(rule.name)
	caster.buffs = caster.get("buffs", {})
	caster.buff_left = caster.get("buff_left", {})
	for k in BUFF_STAT_OPS:
		if ops.has(k):
			var v = eval_num(ops[k], rank, caster, caster)
			caster.buffs[k] = v
			caster.buff_left[k] = maxf(dur, float(ops.get("dur", 0.0)))
	if ops.has("invuln"):
		caster.invuln = maxf(caster.invuln, maxf(dur, op_val(ops, "invuln", rank, dur)))
	if ops.has("phys_immune"):
		caster.phys_immune = maxf(caster.phys_immune, maxf(dur, 4.0))
	if ops.has("stealth"):
		caster.stealth = maxf(caster.stealth, maxf(dur, 10.0))
	if ops.has("unstoppable"):
		caster.unstoppable = maxf(float(caster.get("unstoppable", 0.0)), dur)
	if ops.has("purge"):
		clear_debuffs(caster)
	if ops.has("transform"):
		caster.transformed = dur
		if ops.has("range"):
			caster.bonus_range = maxf(float(caster.get("bonus_range", 0.0)), eval_num(ops["range"], rank, caster, caster))
		if ops.has("splash"):
			caster.cleave = op_val(ops, "splash", rank, 0.4)
		if ops.has("dmg"):
			caster.buffs["dmg"] = float(caster.buffs.get("dmg", 0.0)) + eval_num(ops["dmg"], rank, caster, caster)
			caster.buff_left["dmg"] = dur
		if ops.has("hp"):
			caster.max_hp += eval_num(ops["hp"], rank, caster, caster)
			caster.hp += eval_num(ops["hp"], rank, caster, caster)
		if ops.has("crit"):
			caster.buffs["crit"] = op_val(ops, "crit", rank, 0.0)
		if ops.has("lifesteal"):
			caster.buffs["lifesteal"] = op_val(ops, "lifesteal", rank, 0.0)
			caster.buff_left["lifesteal"] = dur
	if ops.has("taunt"):
		caster.taunt = maxf(caster.taunt, op_val(ops, "taunt", rank, 2.0))
		caster.buffs["armor"] = maxf(float(caster.buffs.get("armor", 0.0)), op_val(ops, "armor", rank, 40.0))
		caster.buff_left["armor"] = maxf(caster.buff_left.get("armor", 0.0), 2.5)
	if ops.has("shield"):
		caster.shield = maxf(caster.shield, eval_num(ops["shield"], rank, caster, caster))
	if ops.has("self_dmg"):
		if ops.has("heal"):
			sim.damage(caster, caster, op_val(ops, "self_dmg", rank, 50.0), "pure", label)
		else:
			caster.buffs["dmg"] = eval_num(ops["self_dmg"], rank, caster, caster)
			caster.buff_left["dmg"] = 9999.0
	if ops.has("borrowed_time"):
		caster.buffs["borrowed_time"] = eval_num(ops["borrowed_time"], rank, caster, caster)
		caster.buff_left["borrowed_time"] = 4.0
	if ops.has("false_promise") and not targets.is_empty():
		var t = targets[0]
		t.false_promise = maxf(float(t.get("false_promise", 0.0)), dur)
	if ops.has("shallow_grave") and not targets.is_empty():
		var t = targets[0]
		t.shallow_grave = maxf(float(t.get("shallow_grave", 0.0)), op_val(ops, "shallow_grave", rank, 5.0))
	if ops.has("mark_x") and not targets.is_empty():
		targets[0].mark_x = caster.pos
		targets[0].mark_x_left = 8.0
	if ops.has("swap_pos") and not target.is_empty():
		var p = caster.pos
		caster.pos = target.pos
		target.pos = p
	elif ops.has("blink_behind") and not target.is_empty():
		var back: Vector2 = target.facing * -45.0
		sim.teleport(caster, target.pos + back)
	elif ops.has("blink") or ops.has("dash") or ops.has("time_walk") or ops.has("charge") or ops.has("hook") or ops.has("blink_to"):
		if rule.target in ["point", "line"] and rule.get("target") != "unit":
			var dest = range_of(rule, ops, rank, caster)
			var aim = caster.get("last_aim", caster.pos + Vector2.RIGHT * dest)
			var vec = aim - caster.pos
			if vec.length() > dest: vec = vec.normalized() * dest
			if ops.has("hook"):
				sim.teleport(caster, caster.pos + vec)
			else:
				sim.teleport(caster, caster.pos + vec)
		elif not target.is_empty():
			sim.teleport(caster, target.pos + (caster.pos - target.pos).normalized() * 45.0)
	elif ops.has("rift") and not target.is_empty():
		var mid = (caster.pos + target.pos) * 0.5
		sim.teleport(caster, mid)
	elif ops.has("siphon") and not target.is_empty():
		var r1 = caster.hp / maxf(1.0, caster.max_hp)
		var r2 = target.hp / maxf(1.0, target.max_hp)
		caster.hp = r2 * caster.max_hp
		target.hp = r1 * target.max_hp
	elif ops.has("teleport_ally") and not target.is_empty():
		sim.teleport(target, caster.get("last_aim", caster.pos))
	elif ops.has("poof"):
		for u in sim.units:
			if int(u.team) == int(caster.team) and u.code == caster.code and u.uid != caster.uid:
				sim.teleport(u, caster.pos)
	elif ops.has("summon") or ops.has("illusion"):
		var count = int(op_val(ops, "count", rank, 1.0))
		if ops.has("illusion"):
			count = maxi(1, int(eval_num(ops["illusion"], rank, caster, caster)))
		var kind = "wisp"
		if ops.has("summon") and ops["summon"] is String:
			kind = str(ops["summon"])
		for i in range(mini(count, 8)):
			var off = Vector2(cos(i * TAU / maxi(1, count)), sin(i * TAU / maxi(1, count))) * 42.0
			if ops.has("illusion") and not ops.has("summon"):
				sim.create_illusion(caster, caster.pos + off, maxf(dur, 20.0), 0.55, "")
			else:
				sim.spawn_minion(caster, kind, caster.pos + off, maxf(dur, 15.0), ops)
	elif ops.has("reflection"):
		for u in sim.units_in_radius(caster.pos, 900.0 * SCALE, caster.team, false):
			sim.create_illusion(caster, u.pos, dur, 0.5, u.code)
	elif ops.has("clone_tempest"):
		sim.create_illusion(caster, caster.pos + Vector2(40, 40), dur, 1.0, caster.code)
	elif ops.has("trap") or ops.has("mine"):
		sim.place_trap(caster, caster.get("last_aim", caster.pos), rule, ops, rank)
	elif ops.has("duel") and not target.is_empty():
		caster.duel_target = target.uid
		target.duel_target = caster.uid
		caster.duel_left = maxf(dur, 4.0)
		target.duel_left = maxf(dur, 4.0)
		sim.record("%s 向 %s 发起决斗！" % [caster.name, target.name])


func _apply_unit_ops(sim: Object, caster: Dictionary, u: Dictionary, rule: Dictionary,
		ops: Dictionary, rank: int, dur: float, friendly: bool) -> void:
	var label = str(rule.name)
	var dtype = str(rule.get("dtype", "magic"))
	# Hybrid heal/damage spells resolve by target affiliation.
	if ops.has("heal") and int(u.team) == int(caster.team):
		var hv = eval_num(ops["heal"], rank, caster, u)
		if hv < 1.0 and str(ops["heal"]).begins_with("maxhp"):
			hv = float(u.max_hp) * hv
		sim.heal(caster, u, hv, label)
	elif ops.has("dmg") and int(u.team) != int(caster.team):
		var dv = eval_num(ops["dmg"], rank, caster, u)
		if ops.has("execute"):
			var threshold = eval_num(ops["execute"], rank, caster, u)
			if u.hp > threshold:
				return
		if ops.has("nethertoxin"):
			dv += eval_num(ops["nethertoxin"], rank, caster, u) * (u.max_hp - u.hp) / maxf(1.0, u.max_hp) * 20.0
		if ops.has("level_bonus"):
			dv += eval_num(ops["level_bonus"], rank, caster, u) * maxi(0, int(caster.level) - int(u.level))
		if ops.has("int_diff"):
			dv = maxf(0.0, float(caster.int) - float(u.int)) * 8.0
		if ops.has("manaburn"):
			var burn = eval_num(ops["manaburn"], rank, caster, u)
			u.mp = maxf(0.0, float(u.mp) - burn)
		if ops.has("self_dmg") and not ops.has("heal"):
			sim.damage(caster, caster, u.hp * op_val(ops, "self_dmg", rank, 0.0), "pure", label)
		sim.damage(caster, u, dv, dtype, label)
		if ops.has("mana") and int(u.team) == int(caster.team):
			u.mp = minf(u.max_mp, u.mp + eval_num(ops["mana"], rank, caster, u))
	elif ops.has("mana") and int(u.team) == int(caster.team):
		u.mp = minf(u.max_mp, u.mp + eval_num(ops["mana"], rank, caster, u))
	elif ops.has("manaburn") or ops.has("manadrain"):
		var mb = eval_num(ops.get("manaburn", ops.get("manadrain", 0.0)), rank, caster, u)
		u.mp = maxf(0.0, float(u.mp) - mb)
		if ops.has("dmg"):
			sim.damage(caster, u, mb * eval_num(ops["dmg"], rank, caster, u), dtype, label)

	# Sustained damage / poison / burn / aura damage
	var dot_keys = ["dps", "poison", "corrosive", "overload"]
	for k in dot_keys:
		if ops.has(k):
			var dps = eval_num(ops[k], rank, caster, u)
			if ops.has("dps") and ops["dps"] is String and str(ops["dps"]).begins_with("maxhp"):
				dps = u.max_hp * float(str(ops["dps"]).split("*")[1])
			if str(k) == "overload" and float(caster.get("projectile_speed", 0.0)) > 0.0:
				dps = op_val(ops, k, rank, 0.0)
			var dtd = maxf(dur, maxf(duration_of(rule, ops, rank), 3.0))
			add_dot(sim, caster, u, dps, dtd, dtype, label)
			if ops.has("heal") and int(u.team) == int(caster.team):
				sim.heal(caster, u, dps * 0.1, label)
	if ops.has("dmg_debuff") and int(u.team) != int(caster.team):
		u.buffs["dmg"] = -eval_num(ops["dmg_debuff"], rank, caster, u)
		u.buff_left["dmg"] = maxf(dur, op_val(ops, "dur", rank, 8.0))
	if ops.has("curse") and int(u.team) != int(caster.team):
		add_dot(sim, caster, u, eval_num(ops["curse"], rank, caster, u), 8.0, "pure", label)
	if ops.has("rupture") and int(u.team) != int(caster.team):
		u.rupture = eval_num(ops["rupture"], rank, caster, u)
		u.rupture_left = maxf(dur, 7.0)
	if ops.has("gas") or ops.has("noheal"):
		u.noheal = maxf(float(u.get("noheal", 0.0)), 10.0)
	if ops.has("doom"):
		u.silence = maxf(u.silence, maxf(dur, 10.0))
		u.doom = maxf(float(u.get("doom", 0.0)), dur)

	# Control effects
	if ops.has("stun"):
		apply_stun(sim, u, op_val(ops, "stun", rank, 0.0))
	if ops.has("break_stun"):
		apply_stun(sim, u, op_val(ops, "break_stun", rank, 1.5))
	if ops.has("sleep"):
		u.sleep = maxf(u.sleep, op_val(ops, "sleep", rank, 2.0))
	if ops.has("hex"):
		u.hex = maxf(u.hex, op_val(ops, "hex", rank, 2.0))
		u.silence = maxf(u.silence, u.hex)
		u.disarm = maxf(u.disarm, u.hex)
	if ops.has("root"):
		u.root = maxf(u.root, op_val(ops, "root", rank, 2.0))
	if ops.has("silence"):
		u.silence = maxf(u.silence, maxf(dur, 2.0))
	if ops.has("disarm"):
		u.disarm = maxf(u.disarm, maxf(dur, 2.0))
	if ops.has("blind"):
		u.blind = maxf(u.blind, clampf(op_val(ops, "blind", rank, 0.5), 0.0, 0.9))
		u.blind_left = maxf(dur, maxf(duration_of(rule, ops, rank), 3.0))
	if ops.has("slow"):
		apply_slow(sim, u, eval_num(ops["slow"], rank, caster, u), maxf(dur, maxf(duration_of(rule, ops, rank), 2.0)))
	if ops.has("aura_slow"):
		apply_slow(sim, u, eval_num(ops["aura_slow"], rank, caster, u), maxf(dur, 3.0))
	if ops.has("aura_as") and int(u.team) != int(caster.team):
		u.buffs["as"] = eval_num(ops["aura_as"], rank, caster, u)
		u.buff_left["as"] = maxf(dur, 3.0)
	if ops.has("dmg") and int(u.team) != int(caster.team) and str(ops["dmg"]).begins_with("maxhp"):
		sim.damage(caster, u, eval_num(ops["dmg"], rank, caster, u), "magic", label)

	# Armor / magic resistance / buffs
	for k in ["armor", "mr", "aura_mr", "aura_dmg", "aura_hp_pct", "aura_dps", "aura_lifesteal", "aura_ranged_dmg"]:
		if ops.has(k):
			var v = eval_num(ops[k], rank, caster, u)
			if k == "aura_dps":
				add_dot(sim, caster, u, v, maxf(dur, 3.0), dtype, label)
			elif k == "aura_hp_pct":
				add_dot(sim, caster, u, u.max_hp * v, maxf(dur, 3.0), "pure", label)
			else:
				u.buffs[k] = v
				u.buff_left[k] = maxf(dur, maxf(duration_of(rule, ops, rank), 3.0))
	for k in BUFF_STAT_OPS:
		if ops.has(k) and not (k == "armor" and ops.has("armor")):
			u.buffs[k] = eval_num(ops[k], rank, caster, u)
			u.buff_left[k] = maxf(dur, 3.0)
	if ops.has("shield"):
		u.shield = maxf(u.shield, eval_num(ops["shield"], rank, caster, u))
	if ops.has("invuln"):
		u.invuln = maxf(u.invuln, maxf(dur, op_val(ops, "invuln", rank, dur)))
	if ops.has("phys_immune") or ops.has("decrepify") or ops.has("fates_edict"):
		u.phys_immune = maxf(u.phys_immune, maxf(dur, 3.0))
	if ops.has("stealth"):
		u.stealth = maxf(u.stealth, maxf(dur, 8.0))
	if ops.has("frost_armor"):
		u.frost_armor = maxf(dur, 30.0)
	if ops.has("purge"):
		clear_debuffs(u)
	if ops.has("gift"):
		pass
	if ops.has("amp"):
		u.buffs["amp"] = op_val(ops, "amp", rank, 0.0)
		u.buff_left["amp"] = maxf(dur, 10.0)
	if ops.has("track"):
		u.tracked = maxf(dur, 20.0)
		u.track_gold = op_val(ops, "bonus_gold", rank, 40.0)
	if ops.has("vendetta"):
		u.buffs["amp"] = op_val(ops, "vendetta", rank, 0.0)
		u.buff_left["amp"] = maxf(dur, 20.0)
	if ops.has("disarm"):
		pass

	# Displacement of enemies
	if ops.has("pull") and int(u.team) != int(caster.team):
		var amount = op_val(ops, "pull", rank, 300.0) * SCALE
		var delta = caster.pos - u.pos
		if delta.length() > 1.0:
			sim.teleport(u, u.pos + delta.normalized() * mini(amount, delta.length() - 20.0))
	elif ops.has("push") and int(u.team) != int(caster.team):
		var pdelta = (u.pos - caster.pos)
		if pdelta.length() > 1.0:
			sim.teleport(u, u.pos + pdelta.normalized() * op_val(ops, "push", rank, 300.0) * SCALE)
	if ops.has("leash") and int(u.team) != int(caster.team):
		u.leash_pos = caster.pos
		u.leash_left = maxf(dur, 3.0)
	if ops.has("time_dilation"):
		u.root = maxf(u.root, op_val(ops, "time_dilation", rank, 2.5))
		u.invuln = maxf(u.invuln, u.root)
	if ops.has("winter_curse"):
		u.cursed_winter = maxf(dur, 2.5)
	if ops.has("trap") and int(u.team) != int(caster.team):
		apply_stun(sim, u, op_val(ops, "stun", rank, 2.0))
	if ops.has("illusion") and int(u.team) != int(caster.team):
		sim.create_illusion(caster, u.pos, 6.0, 0.5, u.code)
	if ops.has("summon") and ops.has("convert"):
		sim.spawn_minion(caster, "converted", u.pos, 60.0, ops)
	if ops.has("illusion_charge"):
		sim.create_illusion(caster, u.pos, 6.0, 0.45, caster.code)
	if ops.has("wisp") and ops.has("summon"):
		pass


static func apply_stun(sim: Object, u: Dictionary, dur: float) -> void:
	if dur <= 0.0: return
	var immune = maxf(float(u.get("invuln", 0.0)), float(u.get("unstoppable", 0.0)))
	if immune > 0.0: return
	u.stun = maxf(float(u.get("stun", 0.0)), dur)
	u.channel_left = 0.0
	if sim.has_method("add_effect"):
		sim.add_effect("stun", u.pos, 24.0, "眩晕")


static func apply_slow(sim: Object, u: Dictionary, pct: float, dur: float) -> void:
	if pct <= 0.0 or dur <= 0.0: return
	if float(u.get("invuln", 0.0)) > 0.0: return
	u.slow = maxf(float(u.get("slow", 0.0)), clampf(pct, 0.0, 0.8))
	u.slow_left = maxf(float(u.get("slow_left", 0.0)), dur)


static func add_dot(sim: Object, caster: Dictionary, u: Dictionary, dps: float, dur: float, dtype: String, label: String) -> void:
	if dps <= 0.0 or dur <= 0.0: return
	u.dots = u.get("dots", [])
	var merged = false
	for d in u.dots:
		if d.label == label and d.src == caster.uid:
			d.dps = maxf(float(d.dps), dps)
			d.left = maxf(float(d.left), dur)
			merged = true
			break
	if not merged:
		u.dots.append({"dps": dps, "left": dur, "dtype": dtype, "label": label, "src": caster.uid})


static func clear_debuffs(u: Dictionary) -> void:
	u.stun = 0.0
	u.silence = 0.0
	u.root = 0.0
	u.hex = 0.0
	u.sleep = 0.0
	u.disarm = 0.0
	u.slow = 0.0
	u.slow_left = 0.0
	u.blind = 0.0
	u.rupture_left = 0.0
	u.dots = []


static func tick_status(sim: Object, u: Dictionary, dt: float) -> void:
	for key in ["stun", "silence", "root", "hex", "sleep", "disarm", "invuln", "phys_immune",
			"stealth", "taunt", "unstoppable", "transformed", "noheal", "doom", "tracked",
			"blind_left", "slow_left", "rupture_left", "leash_left", "duel_left", "false_promise", "shallow_grave"]:
		if float(u.get(key, 0.0)) > 0.0:
			u[key] = maxf(0.0, float(u[key]) - dt)
	if float(u.get("blind_left", 0.0)) <= 0.0: u.blind = 0.0
	if float(u.get("slow_left", 0.0)) <= 0.0: u.slow = 0.0
	if float(u.get("rupture_left", 0.0)) <= 0.0: u.rupture = 0.0
	var bl: Dictionary = u.get("buff_left", {})
	var buffs: Dictionary = u.get("buffs", {})
	for k in bl.keys():
		bl[k] = float(bl[k]) - dt
		if bl[k] <= 0.0:
			bl.erase(k)
			if k != "dmg" or buffs.get(k, 0.0) < 0.0:
				buffs.erase(k)
	var dots: Array = u.get("dots", [])
	for i in range(dots.size() - 1, -1, -1):
		var d: Dictionary = dots[i]
		var src: Dictionary = sim.unit_by_id(int(d.src))
		sim.damage(src, u, float(d.dps) * dt, str(d.dtype), str(d.label))
		d.left = float(d.left) - dt
		if d.left <= 0.0 or int(u.get("hp", 0)) <= 0.0:
			dots.remove_at(i)


## Passive and on-hit skill behaviour (called by the simulation on each attack / cast / hit).
func on_attack(sim: Object, attacker: Dictionary, victim: Dictionary, base_dmg: float) -> void:
	var skills: Array = attacker.get("skills", [])
	var ranks: Array = attacker.get("ranks", [])
	for slot in skills.size():
		if int(ranks[slot]) <= 0: continue
		var rule: Dictionary = skills[slot]
		var ops: Dictionary = rule.get("ops", {})
		var rank = int(ranks[slot])
		if rule.target != "passive": continue
		if ops.has("crit") or ops.has("crit_chance"):
			var chance = op_val(ops, "crit_chance", rank, 0.15)
			if ops.has("evasion") and ops.has("crit"): chance = 0.05
			if sim.rollf() < chance:
				var mult = eval_num(ops["crit"], rank, attacker, victim)
				sim.damage(attacker, victim, base_dmg * maxf(1.2, mult), "physical", rule.name + "·暴击")
		if ops.has("bash") or ops.has("moment"):
			var bc = op_val(ops, "bash", rank, op_val(ops, "moment", rank, 0.15))
			if sim.rollf() < bc:
				apply_stun(sim, victim, op_val(ops, "stun", rank, 1.0))
				if ops.has("bash_dmg"):
					sim.damage(attacker, victim, op_val(ops, "bash_dmg", rank, 30.0), "physical", rule.name)
		if ops.has("backstab") and not attacker.get("visible_to_target", true):
			sim.damage(attacker, victim, base_dmg * eval_num(ops["backstab"], rank, attacker, victim), "physical", rule.name)
		if ops.has("poison") or ops.has("bonus_dmg") or ops.has("arcane") or ops.has("unstable") or ops.has("overload"):
			var key = "poison" if ops.has("poison") else ("arcane" if ops.has("arcane") else ("overload" if ops.has("overload") else "bonus_dmg"))
			var extra = eval_num(ops[key], rank, attacker, victim)
			if key == "arcane": extra = maxf(0.0, float(attacker.int) * extra)
			if extra > 0.0:
				sim.damage(attacker, victim, extra, "magic", rule.name)
			if ops.has("slow"):
				apply_slow(sim, victim, eval_num(ops["slow"], rank, attacker, victim), maxf(2.0, duration_of(rule, ops, rank)))
		if ops.has("manaburn"):
			var burn = minf(victim.mp, eval_num(ops["manaburn"], rank, attacker, victim))
			victim.mp -= burn
			sim.damage(attacker, victim, burn * 0.6, "pure", rule.name)
		if ops.has("lifesteal_pct"):
			sim.heal(attacker, attacker, victim.max_hp * eval_num(ops["lifesteal_pct"], rank, attacker, victim) * 0.15, rule.name)
		if ops.has("stack_dmg") and not ops.has("stack_as"):
			attacker.hit_stack = mini(int(op_val(ops, "stack_max", rank, 12.0)), int(attacker.get("hit_stack", 0)) + 1)
			sim.damage(attacker, victim, float(attacker.hit_stack) * eval_num(ops["stack_dmg"], rank, attacker, victim), "physical", rule.name)
		if ops.has("stack_as") or ops.has("stack_armor"):
			attacker.hit_stack = mini(int(op_val(ops, "stack_max", rank, 10.0)), int(attacker.get("hit_stack", 0)) + 1)
			if ops.has("stack_as"):
				attacker.buffs["as"] = float(attacker.hit_stack) * eval_num(ops["stack_as"], rank, attacker, attacker)
				attacker.buff_left["as"] = 10.0
			if ops.has("stack_armor"):
				attacker.buffs["armor"] = float(attacker.hit_stack) * eval_num(ops["stack_armor"], rank, attacker, attacker)
				attacker.buff_left["armor"] = 10.0
		if ops.has("soul_dmg"):
			attacker.souls = int(attacker.get("souls", 0)) + 1
			var cap = int(op_val(ops, "soul_max", rank, 20.0))
			attacker.souls = mini(attacker.souls, cap)
			# Soul bonus is applied to attack damage by the sim.
		if ops.has("desolate"):
			var allies_near = sim.allies_in_radius(victim.pos, attacker.team, 300.0 * SCALE, [attacker.uid])
			if allies_near.is_empty():
				sim.damage(attacker, victim, eval_num(ops["desolate"], rank, attacker, victim), "pure", rule.name)
		if ops.has("double") and sim.rollf() < 0.4:
			sim.damage(attacker, victim, base_dmg * 0.85, "physical", rule.name)
		if ops.has("cleave") or ops.has("splash") or ops.has("bounce"):
			var pct = eval_num(ops.get("cleave", ops.get("splash", ops.get("bounce", 0.0))), rank, attacker, victim)
			if pct < 1.0:
				var aoe = op_val(ops, "a", rank, 250.0) * SCALE
				for other in sim.units_in_radius(victim.pos, aoe, attacker.team, false):
					if other.uid != victim.uid:
						sim.damage(attacker, other, base_dmg * pct, "physical", rule.name)
		if ops.has("corrosive"):
			for other in sim.units_in_radius(victim.pos, op_val(ops, "a", rank, 250.0) * SCALE, attacker.team, false):
				sim.damage(attacker, other, eval_num(ops["corrosive"], rank, attacker, victim), "magic", rule.name)
		if ops.has("dps") and ops.has("channel"):
			pass


func on_damaged(sim: Object, victim: Dictionary, attacker: Dictionary, amount: float) -> void:
	if int(victim.get("hp", 0)) <= 0: return
	var skills: Array = victim.get("skills", [])
	var ranks: Array = victim.get("ranks", [])
	for slot in skills.size():
		if int(ranks[slot]) <= 0: continue
		var rule: Dictionary = skills[slot]
		if rule.target != "passive": continue
		var ops: Dictionary = rule.get("ops", {})
		var rank = int(ranks[slot])
		if ops.has("thorns"):
			var thorns = eval_num(ops["thorns"], rank, victim, attacker)
			if thorns < 1.0: thorns = amount * thorns
			if not attacker.is_empty() and attacker.uid != victim.uid:
				sim.damage(victim, attacker, thorns, "pure", rule.name)
		if ops.has("helix"):
			victim.helix_hits = int(victim.get("helix_hits", 0)) + 1
			var need = int([7, 6, 5, 4][mini(rank - 1, 3)])
			if victim.helix_hits >= need and sim.rollf() < 0.35:
				victim.helix_hits = 0
				var dmg = eval_num(ops["helix"], rank, victim, attacker)
				sim.add_effect("helix", victim.pos, 120.0, rule.name)
				for u in sim.units_in_radius(victim.pos, op_val(ops, "a", rank, 400.0) * SCALE, victim.team, false):
					sim.damage(victim, u, dmg, "pure", rule.name)
		if ops.has("back_reduce") or ops.has("side_reduce"):
			pass
		if ops.has("damage_reduce"):
			pass
		if ops.has("mana_shield"):
			var pct = eval_num(ops["mana_shield"], rank, victim, victim)
			var absorb = minf(victim.mp, amount * pct)
			victim.mp -= absorb
		if ops.has("armor") and rule.get("name") == "崎岖外表" and not attacker.is_empty():
			if sim.rollf() < 0.1:
				apply_stun(sim, attacker, op_val(ops, "stun", rank, 0.6))
		if ops.has("stack_armor") and ops.has("regen"):
			victim.hit_stack = mini(20, int(victim.get("hit_stack", 0)) + 1)
			victim.buffs["armor"] = float(victim.hit_stack) * eval_num(ops["stack_armor"], rank, victim, victim)
			victim.buff_left["armor"] = 8.0
		if ops.has("reincarnate"):
			victim.reincarnate_rank = rank


func tick_channel(sim: Object, u: Dictionary, dt: float) -> void:
	if float(u.get("channel_left", 0.0)) <= 0.0: return
	var rule: Dictionary = u.get("channel_rule", {})
	if rule.is_empty(): return
	var ops: Dictionary = rule.get("ops", {})
	var rank: int = maxi(1, int(u.get("ranks", [0, 0, 0, 0])[int(rule.get("slot", 0))]))
	u.channel_left = maxf(0.0, float(u.channel_left) - dt)
	u.channel_tick = float(u.get("channel_tick", 0.0)) - dt
	if u.channel_tick > 0.0: return
	u.channel_tick += 0.2
	var label = str(rule.name)
	var area = radius_of(rule, ops, rank)
	if ops.has("field_dmg"):
		var ang = sim.rollf() * TAU
		var rad = sim.rollf_range(0.2 * area, area)
		var spot = u.pos + Vector2(cos(ang), sin(ang)) * rad
		sim.add_effect("field", spot, 60.0, label)
		for foe in sim.units_in_radius(spot, 200.0 * SCALE, u.team, false):
			sim.damage(u, foe, eval_num(ops["field_dmg"], rank, u, foe), "magic", label)
			apply_slow(sim, foe, op_val(ops, "slow", rank, 0.4), 0.6)
	elif ops.has("dps"):
		for foe in sim.units_in_radius(u.pos, area, u.team, false):
			sim.damage(u, foe, eval_num(ops["dps"], rank, u, foe) * 0.2, "magic", label)
		if ops.has("heal"):
			sim.heal(u, u, eval_num(ops["heal"], rank, u, u) * 0.2, label)
	elif ops.has("channel") and ops.channel is String:
		var key = str(ops.channel)
		var val = eval_num(ops[key], rank, u, u) if ops.has(key) else 0.0
		if key == "slash" or key == "shots" or key == "robots" or key == "meteor" or key == "beam" or key == "rocket":
			var foe = sim.nearest_enemy(u.pos, u.team, range_of(rule, ops, rank, u))
			if not foe.is_empty() and ops.has("dmg"):
				sim.damage(u, foe, eval_num(ops["dmg"], rank, u, foe) * 0.4, rule.dtype, label)
			if key == "meteor" or key == "rocket":
				var spot2 = u.pos + Vector2(sim.rollf_range(-1, 1), sim.rollf_range(-1, 1)) * area * 0.8
				sim.add_effect("meteor", spot2, 70.0, label)
				for e in sim.units_in_radius(spot2, 180.0 * SCALE, u.team, false):
					sim.damage(u, e, val * 0.5, "magic", label)
		elif key == "wave":
			for foe in sim.units_in_radius(u.pos, area, u.team, false):
				sim.damage(u, foe, eval_num(ops["dmg"], rank, u, foe) * 0.35, "magic", label)
				apply_stun(sim, foe, op_val(ops, "stun", rank, 0.4))
	elif ops.has("fatal_bonds"):
		pass
