extends RefCounted
## Complete Dota 1 (6.83d) 5v5 simulation on the three-lane map.
## Headless-safe: no Node or SceneTree dependency. Driven by step(dt).

const Catalog = preload("res://scenes/dota_full/catalog.gd")
const SkillEngine = preload("res://scenes/dota_full/skill_engine.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
const AI = preload("res://scenes/dota_full/ai.gd")

const WORLD = 6400.0
const SCALE = 0.16
const MAP_PX = WORLD * SCALE  # 1024
const MAX_LEVEL = 25
const XP_TABLE = [0, 200, 500, 900, 1400, 2000, 2600, 3200, 3800, 4400, 5000,
	5600, 6200, 6800, 7400, 8000, 8600, 9200, 9800, 10400, 11000, 11600, 12200, 12800, 13400, 14000]

# Waypoints in 6.83d map units. Sentinel (team 0) starts bottom-left,
# Scourge (team 1) starts top-right.
const LANES = {
	"top": [Vector2(400, 6000), Vector2(400, 3200), Vector2(400, 400), Vector2(3200, 400), Vector2(6000, 400)],
	"mid": [Vector2(400, 6000), Vector2(2000, 4400), Vector2(3200, 3200), Vector2(4400, 2000), Vector2(6000, 400)],
	"bot": [Vector2(400, 6000), Vector2(3200, 6000), Vector2(6000, 6000), Vector2(6000, 3200), Vector2(6000, 400)],
}
const TOWER_SPOTS = {
	"top": [[Vector2(1100, 5900), Vector2(400, 4600), Vector2(400, 1900)],
			[Vector2(5300, 500), Vector2(6000, 1800), Vector2(6000, 4500)]],
	"mid": [[Vector2(1250, 5150), Vector2(2550, 3850), Vector2(4050, 2350)],
			[Vector2(5150, 1250), Vector2(3850, 2550), Vector2(2350, 4050)]],
	"bot": [[Vector2(5900, 5300), Vector2(4600, 6000), Vector2(1900, 6000)],
			[Vector2(500, 1100), Vector2(1800, 400), Vector2(4500, 400)]],
}
const RAX_SPOTS = {
	0: [Vector2(700, 5700), Vector2(1000, 5600)],
	1: [Vector2(5700, 700), Vector2(5400, 1000)],
}
const FOUNTAIN = {0: Vector2(200, 6200), 1: Vector2(6200, 200)}
const BASE_SPOT = {0: Vector2(300, 6100), 1: Vector2(6100, 300)}
const RUNE_SPOTS = [Vector2(2200, 4200), Vector2(4200, 2200)]
const ROSHAN_SPOT = Vector2(4200, 3600)
# Jungle camp anchors (six per side, plus ancient camps)
const CAMP_SPOTS = {
	0: [Vector2(1900, 4700), Vector2(2700, 4900), Vector2(1400, 3600),
		Vector2(2500, 3300), Vector2(4200, 5100), Vector2(4600, 4500)],
	1: [Vector2(4500, 1700), Vector2(3700, 1500), Vector2(5000, 2800),
		Vector2(3900, 3100), Vector2(2200, 1300), Vector2(1800, 1900)],
}

var engine = SkillEngine.new()
var brain = AI.new()
var rng = RandomNumberGenerator.new()
var units: Array = []
var heroes: Array = []
var towers: Array = []
var structures: Array = []
var effects: Array = []
var events: Array = []
var traps: Array = []
var queued_spells: Array = []
var runes: Array = []
var camps: Array = []
var couriers: Array = []
var roshan: Dictionary = {}
var player_hero: Dictionary = {}
var winner = ""
var clock = 0.0
var night_left = 0.0
var wave_number = 0
var next_wave = 0.0
var next_rune = 120.0
var roshan_respawn = 0.0
var next_camp = 60.0
var _seq = 0
var _uids = {}
var _wave_period = 30.0
var score = [{"kills": 0, "deaths": 0, "towers": 0}, {"kills": 0, "deaths": 0, "towers": 0}]
var buyback_cd = [0.0, 0.0]


func setup(player_hero_id: String = "Nfir", ally_ids: Array = [], enemy_ids: Array = [], seed: int = 683) -> void:
	units.clear()
	heroes.clear()
	towers.clear()
	structures.clear()
	effects.clear()
	events.clear()
	traps.clear()
	queued_spells.clear()
	runes.clear()
	camps.clear()
	couriers.clear()
	_uids.clear()
	winner = ""
	clock = 0.0
	night_left = 0.0
	wave_number = 0
	next_wave = 3.0
	next_rune = 120.0
	roshan_respawn = 0.0
	next_camp = 30.0
	_seq = 0
	score = [{"kills": 0, "deaths": 0, "towers": 0}, {"kills": 0, "deaths": 0, "towers": 0}]
	buyback_cd = [0.0, 0.0]
	rng.seed = seed
	brain.bind(self)

	var pool: Array = []
	for h in Catalog.heroes().values():
		pool.append(h.id)
	var picked: Array = [player_hero_id]
	for id in ally_ids:
		if id != player_hero_id and not picked.has(id): picked.append(id)
	var enemy_pool: Array = pool.duplicate()
	for id in picked: enemy_pool.erase(id)
	for id in enemy_ids:
		if enemy_pool.has(id) and not picked.has(id): picked.append(id)
	while picked.size() < 10:
		var c: String = String(enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)])
		if not picked.has(c):
			picked.append(c)
		enemy_pool.erase(c)

	var lanes = ["top", "mid", "bot", "top", "bot"]
	for i in range(5):
		var u = make_hero(String(picked[i]), 0, lanes[i], FOUNTAIN[0] + Vector2(60 + i * 20, -40))
		u.player = (i == 0)
		heroes.append(u)
		units.append(u)
	for i in range(5):
		var u = make_hero(String(picked[5 + i]), 1, lanes[i], FOUNTAIN[1] + Vector2(-60 - i * 20, 40))
		heroes.append(u)
		units.append(u)
	player_hero = heroes[0]

	for lane in LANES.keys():
		for team in [0, 1]:
			for tier in range(3):
				var pos: Vector2 = TOWER_SPOTS[lane][team][tier] * SCALE
				var t = make_structure("tower", team, pos, lane, tier)
				towers.append(t)
				units.append(t)
	for team in [0, 1]:
		for i in range(2):
			var r = make_structure("rax", team, RAX_SPOTS[team][i] * SCALE, "", i)
			structures.append(r)
			units.append(r)
		var b = make_structure("base", team, BASE_SPOT[team] * SCALE, "", 0)
		structures.append(b)
		units.append(b)
		var f = make_structure("fountain", team, FOUNTAIN[team] * SCALE, "", 0)
		structures.append(f)
		units.append(f)
		couriers.append(make_courier(team))
		for spot in CAMP_SPOTS[team]:
			camps.append({"pos": spot * SCALE, "team": team, "left": 30.0, "units": [], "tier": 1})
	roshan = make_structure("roshan", -1, ROSHAN_SPOT * SCALE, "", 0)
	roshan.alive = true
	roshan.respawn = 0.0
	units.append(roshan)
	for spot in RUNE_SPOTS:
		runes.append({"pos": spot * SCALE, "kind": "", "left": 0.0})
	record("开局：近卫 %s 等 vs 天灾 %s 等" % [heroes[0].name, heroes[5].name])


func make_unit(kind: String, team: int, pos: Vector2, name: String) -> Dictionary:
	_seq += 1
	var u = {
		"uid": _seq, "kind": kind, "team": team, "code": "", "name": name,
		"pos": pos, "facing": Vector2.RIGHT if team == 0 else Vector2.LEFT,
		"hp": 100.0, "max_hp": 100.0, "mp": 0.0, "max_mp": 0.0,
		"hp_regen": 0.0, "mp_regen": 0.0,
		"str": 10.0, "agi": 10.0, "int": 10.0,
		"armor": 0.0, "mr": 0.25, "dmg": 20.0,
		"attack_range": 100.0, "attack_period": 1.0, "attack_cd": 0.0,
		"speed": 300.0 * SCALE, "radius": 12.0,
		"level": 1, "xp": 0, "gold": 603, "ranks": [0, 0, 0, 0], "skill_points": 0,
		"skills": [], "cast_cd": [0.0, 0.0, 0.0, 0.0],
		"inventory": [], "stash": [], "bag": [],
		"stun": 0.0, "silence": 0.0, "root": 0.0, "hex": 0.0, "sleep": 0.0,
		"disarm": 0.0, "slow": 0.0, "slow_left": 0.0, "blind": 0.0, "blind_left": 0.0,
		"invuln": 0.0, "phys_immune": 0.0, "stealth": 0.0, "shield": 0.0,
		"taunt": 0.0, "unstoppable": 0.0, "transformed": 0.0, "noheal": 0.0,
		"doom": 0.0, "tracked": 0.0, "track_gold": 0.0, "frost_armor": 0.0,
		"rupture": 0.0, "rupture_left": 0.0, "leash_pos": Vector2.ZERO, "leash_left": 0.0,
		"false_promise": 0.0, "shallow_grave": 0.0, "mark_x": Vector2.ZERO, "mark_x_left": 0.0,
		"duel_target": -1, "duel_left": 0.0, "cursed_winter": 0.0,
		"buffs": {}, "buff_left": {}, "dots": [],
		"channel_left": 0.0, "channel_tick": 0.0, "channel_rule": {},
		"projectiles": [], "attacking": null, "move_goal": Vector2.ZERO,
		"order": "hold", "lane": "mid", "waypoint": 1, "respawn": 0.0,
		"alive": true, "casts": 0, "kills": 0, "deaths": 0, "assists": 0,
		"damage_dealt": 0.0, "last_hit": 0, "denies": 0, "net_worth": 603,
		"player": false, "visible": {0: true, 1: true},
		"bonus_range": 0.0, "cleave": 0.0, "hit_stack": 0, "helix_hits": 0,
		"souls": 0, "orb_str": 0, "orb_agi": 0, "orb_int": 0, "orb_ms": 0, "orb_dmg": 0,
		"hp_snapshot": 0.0, "reincarnate_rank": 0, "last_damage_from": -1,
		"last_aim": Vector2.ZERO, "denied": false, "creep_score": 0,
	}
	_uids[u.uid] = u
	return u


func make_hero(hero_id: String, team: int, lane: String, pos: Vector2) -> Dictionary:
	var rec: Dictionary = Catalog.hero(hero_id)
	var s: Dictionary = rec.get("stats", {})
	var u = make_unit("hero", team, pos, String(rec.get("name", hero_id)))
	u.code = hero_id
	u.lane = lane
	var str0 = float(s.get("str", 16))
	var agi0 = float(s.get("agi", 16))
	var int0 = float(s.get("intel", 16))
	u.str = str0
	u.agi = agi0
	u.int = int0
	u.str_gain = float(s.get("str_gain", 1.5))
	u.agi_gain = float(s.get("agi_gain", 1.5))
	u.int_gain = float(s.get("intel_gain", 1.5))
	u.max_hp = 150.0 + str0 * 19.0
	u.hp = u.max_hp
	u.max_mp = int0 * 13.0
	u.mp = u.max_mp
	u.hp_regen = float(s.get("hp_regen", 0.0)) + str0 * 0.03
	u.mp_regen = 0.6 + int0 * 0.04
	u.armor = float(s.get("armor", 1.0)) + agi0 * 0.14
	u.dmg = float(s.get("attack_base", 20)) + (str0 if _is_melee(s) else agi0)
	u.attack_range = maxf(120.0, float(s.get("attack_range", 128))) * SCALE
	u.attack_period = maxf(0.35, float(s.get("attack_period", 1.7)))
	u.speed = float(s.get("speed", 290)) * SCALE * 1.15
	u.sight_day = float(s.get("sight_day", 6)) * 300.0 * SCALE
	u.sight_night = float(s.get("sight_night", 3)) * 300.0 * SCALE
	u.radius = 24.0 * SCALE
	u.gold = 603
	u.base_dmg = float(s.get("attack_base", 20))
	u.base_armor = float(s.get("armor", 1.0))
	u.base_period = maxf(0.35, float(s.get("attack_period", 1.7)))
	u.base_speed = float(s.get("speed", 290)) * SCALE
	u.base_hp_regen = float(s.get("hp_regen", 0.0))
	u.melee = _is_melee(s)
	u.skills = []
	for slot in rec.get("skills", []):
		var sid: String = String(slot.id)
		var r: Dictionary = Catalog.behavior(sid)
		if not r.is_empty():
			u.skills.append(r.duplicate(true))
	u.hp_snapshot = u.hp
	return u


static func _is_melee(s: Dictionary) -> bool:
	return float(s.get("attack_range", 128)) <= 250.0


func make_structure(kind: String, team: int, pos: Vector2, lane: String, tier: int) -> Dictionary:
	var u = make_unit(kind, team, pos, "")
	u.lane = lane
	u.tier = tier
	u.radius = (44.0 if kind == "tower" else 60.0) * SCALE
	u.attack_range = (700.0 if kind == "tower" else (900.0 if kind == "fountain" else 0.0)) * SCALE
	u.attack_period = 0.85 if kind == "tower" else 0.6
	u.speed = 0.0
	u.armor = 12.0 if kind == "tower" else 20.0
	u.mr = 0.7
	u.alive = true
	if kind == "tower":
		u.name = "%s路%d塔" % [lane_name(lane), tier + 1]
		u.max_hp = 950.0 + tier * 110.0
		u.hp = u.max_hp
		u.dmg = 75.0 + tier * 12.0
		u.gold_value = 125 + tier * 75
	elif kind == "rax":
		u.name = "兵营%d" % (tier + 1)
		u.max_hp = 1500.0
		u.hp = u.max_hp
		u.dmg = 0.0
		u.gold_value = 100
	elif kind == "base":
		u.name = "世界之树" if team == 0 else "冰封王座"
		u.max_hp = 3000.0
		u.hp = u.max_hp
		u.dmg = 0.0
		u.gold_value = 0
	elif kind == "fountain":
		u.name = "泉水"
		u.max_hp = 99999.0
		u.hp = u.max_hp
		u.dmg = 90.0
		u.gold_value = 0
	elif kind == "roshan":
		u.name = "肉山"
		u.team = -1
		u.max_hp = 6000.0
		u.hp = u.max_hp
		u.dmg = 120.0
		u.armor = 6.0
		u.attack_range = 130.0 * SCALE
		u.gold_value = 600
	return u


func make_courier(team: int) -> Dictionary:
	var u = make_unit("courier", team, FOUNTAIN[team], "信使")
	u.max_hp = 75.0
	u.hp = 75.0
	u.speed = 350.0 * SCALE
	u.radius = 10.0
	u.dmg = 0.0
	u.attack_range = 0.0
	return u


static func lane_name(lane: String) -> String:
	return {"top": "上", "mid": "中", "bot": "下"}.get(lane, "野")


func record(text: String) -> void:
	events.append({"t": clock, "text": text})
	if events.size() > 600: events.pop_front()


func rollf() -> float:
	return rng.randf()


func rollf_range(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func unit_by_id(uid: int) -> Dictionary:
	return _uids.get(uid, {})


func add_effect(kind: String, pos: Vector2, radius: float, label: String = "") -> void:
	effects.append({"kind": kind, "pos": pos, "radius": radius, "label": label, "life": 0.6})
	if effects.size() > 140: effects.pop_front()


func queue_spell(caster: Dictionary, rule: Dictionary, rank: int, aim: Vector2, center: Vector2, delay: float) -> void:
	queued_spells.append({"t": clock + delay, "caster": caster.uid, "rule": rule,
		"rank": rank, "aim": aim, "center": center})


func teleport(u: Dictionary, pos: Vector2) -> void:
	u.pos = Vector2(clampf(pos.x, 20.0, MAP_PX - 20.0), clampf(pos.y, 20.0, MAP_PX - 20.0))
	add_effect("blink", u.pos, 26.0, "")


func units_in_radius(center: Vector2, radius: float, team: int, friendly: bool) -> Array:
	var out: Array = []
	for u in units:
		if not bool(u.get("alive", true)) or float(u.get("hp", 0.0)) <= 0.0: continue
		if team < 0:
			out.append(u)
			continue
		if friendly and int(u.team) != int(team): continue
		if not friendly and int(u.team) == int(team): continue
		if u.pos.distance_to(center) <= radius + float(u.get("radius", 0.0)):
			out.append(u)
	return out


func allies_in_radius(center: Vector2, team: int, radius: float, exclude: Array = []) -> Array:
	var out: Array = []
	for u in units:
		if not bool(u.get("alive", true)): continue
		if int(u.team) != int(team) or exclude.has(u.uid): continue
		if u.pos.distance_to(center) <= radius: out.append(u)
	return out


func nearest_enemy(pos: Vector2, team: int, max_range: float, exclude: Array = []) -> Dictionary:
	var best: Dictionary = {}
	var bd = max_range
	for u in units:
		if not bool(u.get("alive", true)) or int(u.team) == int(team) or exclude.has(u.uid): continue
		var d: float = u.pos.distance_to(pos)
		if d < bd:
			bd = d
			best = u
	return best


func nearest_ally(pos: Vector2, team: int, max_range: float, exclude: Array = []) -> Dictionary:
	var best: Dictionary = {}
	var bd = max_range
	for u in units:
		if not bool(u.get("alive", true)) or int(u.team) != int(team) or exclude.has(u.uid): continue
		var d: float = u.pos.distance_to(pos)
		if d < bd:
			bd = d
			best = u
	return best


func damage(source: Dictionary, target: Dictionary, amount: float, dtype: String = "magic", label: String = "") -> float:
	if target.is_empty() or not bool(target.get("alive", true)) or float(target.hp) <= 0.0: return 0.0
	if amount <= 0.0: return 0.0
	if float(target.get("invuln", 0.0)) > 0.0: return 0.0
	if dtype == "physical" and float(target.get("phys_immune", 0.0)) > 0.0: return 0.0
	if int(target.team) >= 0 and int(source.get("team", -2)) == int(target.team) and label != "自伤":
		return 0.0
	var dealt = amount
	if dtype == "physical":
		var arm = armor_of(target)
		dealt = amount * 100.0 / (100.0 + maxf(-60.0, arm) * 6.0)
	elif dtype == "magic":
		dealt = amount * clampf(1.0 - float(target.get("mr", 0.25)), 0.05, 0.95)
	var amp = float(target.get("buffs", {}).get("amp", 0.0))
	if amp > 0.0: dealt *= 1.0 + amp
	if float(target.get("shield", 0.0)) > 0.0:
		var absorb = minf(float(target.shield), dealt)
		target.shield = float(target.shield) - absorb
		dealt -= absorb
	if target.kind == "hero" and float(target.get("shallow_grave", 0.0)) > 0.0 and dealt >= float(target.hp):
		target.hp = 1.0
		target.shallow_grave = 0.0
		return dealt
	if target.kind == "hero" and float(target.get("false_promise", 0.0)) > 0.0 and dealt >= float(target.hp):
		target.hp = maxf(1.0, float(target.hp) - dealt * 0.4)
		heal(source, target, float(target.hp) * 2.0, "虚妄诺言")
		target.false_promise = 0.0
		return dealt
	var before = float(target.hp)
	target.hp = maxf(0.0, float(target.hp) - dealt)
	if target.kind == "hero":
		target.hp_snapshot = maxf(target.hp_snapshot, before)
		if not source.is_empty(): target.last_damage_from = source.uid
	if not source.is_empty() and int(source.get("uid", -1)) != int(target.uid):
		source.damage_dealt = float(source.get("damage_dealt", 0.0)) + dealt
	if target.kind != "hero" or label != "":
		if label != "" and target.kind == "hero" and int(source.get("team", -2)) != int(target.team):
			pass
	if target.kind == "hero" and float(target.get("rupture_left", 0.0)) > 0.0 and target.pos.distance_to(Vector2(target.get("leash_pos", target.pos))) > 30.0:
		pass
	engine.on_damaged(self, target, source, dealt)
	if float(target.hp) <= 0.0:
		on_death(target, source, label)
	return dealt


func heal(source: Dictionary, target: Dictionary, amount: float, label: String = "") -> void:
	if target.is_empty() or not bool(target.get("alive", true)) or amount <= 0.0: return
	if float(target.get("noheal", 0.0)) > 0.0: return
	target.hp = minf(float(target.max_hp), float(target.hp) + amount)


static func armor_of(u: Dictionary) -> float:
	var buffs: Dictionary = u.get("buffs", {})
	return float(u.get("armor", 0.0)) + float(buffs.get("armor", 0.0)) + float(u.get("bonus_armor", 0.0))


func xp_needed(level: int) -> int:
	return XP_TABLE[mini(level, XP_TABLE.size() - 1)]


func grant_gold(u: Dictionary, amount: float, reliable = false) -> void:
	if u.kind != "hero": return
	if reliable:
		u.gold += int(amount)
	else:
		u.gold += int(amount)
	u.net_worth = float(u.gold)


func grant_xp(u: Dictionary, amount: float) -> void:
	if u.kind != "hero" or int(u.level) >= MAX_LEVEL or not bool(u.alive): return
	u.xp = float(u.xp) + amount
	while int(u.level) < MAX_LEVEL and float(u.xp) >= float(xp_needed(int(u.level))):
		u.xp -= float(xp_needed(int(u.level)))
		u.level = int(u.level) + 1
		u.skill_points = int(u.skill_points) + 1
		u.str += u.str_gain
		u.agi += u.agi_gain
		u.int += u.int_gain
		u.max_hp += u.str_gain * 19.0
		u.hp += u.str_gain * 19.0
		u.max_mp += u.int_gain * 13.0
		u.mp += u.int_gain * 13.0
		if u.player:
			record("%s 升到 %d 级，获得 1 点技能点" % [u.name, u.level])


func on_hero_cast(caster: Dictionary, rule: Dictionary) -> void:
	var ranks: Array = caster.get("ranks", [])
	for slot in caster.skills.size():
		if int(ranks[slot]) <= 0: continue
		var r: Dictionary = caster.skills[slot]
		var ops: Dictionary = r.get("ops", {})
		if ops.has("aftershock_dmg"):
			var rank = int(ranks[slot])
			for foe in units_in_radius(caster.pos, 500.0 * SCALE, caster.team, false):
				damage(caster, foe, SkillEngine.eval_num(ops["aftershock_dmg"], rank, caster, foe), "magic", r.name)
				SkillEngine.apply_stun(self, foe, SkillEngine.op_val(ops, "aftershock_stun", rank, 0.3))
		var mrank = int(ranks[slot])
		if ops.has("multicast") and rng.randf() < SkillEngine.op_val(ops, "multicast", mrank, 0.3):
			# Extra cast: refund part of the cooldown for a rapid follow-up.
			caster.cast_cd[int(rule.get("slot", 0))] = maxf(0.0, float(caster.cast_cd[int(rule.get("slot", 0))]) * 0.35)
			record("%s 触发「多重施法」" % caster.name)


func on_death(u: Dictionary, source: Dictionary, label: String) -> void:
	if not bool(u.get("alive", true)): return
	u.alive = false
	u.hp = 0.0
	u.channel_left = 0.0
	u.dots.clear()
	if u.kind == "hero" and int(u.get("reincarnate_rank", 0)) > 0 and rng.randf() < 0.85:
		u.alive = true
		u.hp = u.max_hp * 0.6
		u.mp = u.max_mp * 0.6
		u.reincarnate_rank = 0
		add_effect("spell", u.pos, 60.0, "重生")
		record("%s 触发「重生」" % u.name)
		return
	if u.kind == "hero":
		u.deaths += 1
		u.respawn = 8.0 + float(u.level) * 2.6
		score[int(u.team)].deaths += 1
		var killer: Dictionary = source if not source.is_empty() else {}
		if int(killer.get("team", -2)) != int(u.team) and killer.kind == "hero":
			killer.kills += 1
			score[int(killer.team)].kills += 1
			var bounty = 200.0 + float(u.level) * 30.0 + float(u.get("net_worth", 0.0)) * 0.02
			if float(u.get("tracked", 0.0)) > 0.0:
				bounty += float(u.get("track_gold", 0.0))
				u.tracked = 0.0
			grant_gold(killer, bounty)
			grant_xp(killer, 120.0 + float(u.level) * 18.0)
			if float(u.get("vendetta", 0.0)) > 0.0 or float(u.get("last_word", 0.0)) > 0.0:
				killer.cast_cd[3] = 0.0
			for ally in heroes:
				if int(ally.team) == int(killer.team) and ally.uid != killer.uid and ally.pos.distance_to(u.pos) < 1000.0 * SCALE:
					ally.assists += 1
					grant_gold(ally, bounty * 0.5)
					grant_xp(ally, 60.0 + float(u.level) * 9.0)
		record("%s 击杀了 %s%s" % [killer.get("name", "中立生物"), u.name, ("（" + label + "）" if label != "" else "")])
	elif u.kind == "creep" or u.kind == "neutral" or u.kind == "summon" or u.kind == "illusion":
		var gold = rng.randf_range(38.0, 48.0) if u.kind == "creep" else rng.randf_range(30.0, 90.0)
		var xp = 62.0 if u.kind == "creep" else 50.0
		if u.get("creep_type", "") == "ranged":
			gold = rng.randf_range(43.0, 53.0); xp = 41.0
		elif u.get("creep_type", "") == "siege":
			gold = rng.randf_range(66.0, 80.0); xp = 88.0
		if not source.is_empty() and int(source.get("team", -2)) >= 0:
			grant_gold(source, gold)
			_reward_nearby(u.pos, int(source.team), xp)
	elif u.kind == "tower" or u.kind == "rax":
		var nt = int(u.team)
		score[1 - nt].towers += 1
		var tgold = float(u.get("gold_value", 150))
		for h in heroes:
			if int(h.team) != nt:
				grant_gold(h, tgold)
				grant_xp(h, 150.0)
		record("%s 被摧毁！" % u.name)
	elif u.kind == "base":
		winner = "近卫军团" if int(u.team) == 1 else "天灾军团"
		record("%s 被摧毁，%s 获胜！" % [u.name, winner])
	elif u.kind == "roshan":
		u.alive = false
		u.respawn = 360.0
		for h in heroes:
			if int(h.team) == int(source.get("team", -2)):
				grant_gold(h, 300.0)
				h.immortal = true
		record("肉山被击杀，%s 获得不朽之守护" % source.get("name", ""))
	add_effect("death", u.pos, 45.0, u.name)
	# Dead units stay in the array with alive=false until the end of the frame;
	# every query filters by alive, so removing mid-iteration is avoided.


func _reward_nearby(pos: Vector2, team: int, xp: float) -> void:
	var takers: Array = []
	for h in heroes:
		if int(h.team) == team and bool(h.alive) and h.pos.distance_to(pos) <= 1000.0 * SCALE:
			takers.append(h)
	if takers.is_empty(): return
	var share = xp / float(takers.size())
	for h in takers:
		grant_xp(h, share)
		if h.kind == "hero":
			h.last_hit += 1


func spawn_minion(caster: Dictionary, kind: String, pos: Vector2, duration: float, ops: Dictionary) -> Dictionary:
	var m = make_unit("summon", int(caster.team), pos, kind)
	m.life = duration
	m.summon_kind = kind
	m.speed = 320.0 * SCALE
	m.attack_range = 450.0 * SCALE
	m.attack_period = 1.1
	m.hp_regen = float(ops.get("regen", 2.0))
	if kind == "healing_ward":
		m.max_hp = 150.0; m.hp = 150.0; m.dmg = 0.0; m.attack_range = 0.0
		m.heal_rate = SkillEngine.op_val(ops, "heal", 1, 3.0) / 100.0
	elif kind.contains("ward") or kind == "tombstone" or kind == "ice_fragment" or kind == "spiderling":
		m.max_hp = 200.0; m.hp = 200.0; m.dmg = 22.0; m.attack_range = 400.0 * SCALE
	elif kind == "bear":
		m.max_hp = 900.0; m.hp = 900.0; m.dmg = 45.0; m.attack_range = 100.0 * SCALE
	elif kind == "inferno":
		m.max_hp = 1200.0; m.hp = 1200.0; m.dmg = 65.0; m.attack_range = 100.0 * SCALE
	elif kind == "treant" or kind == "wolf" or kind == "elementals" or kind == "familiar":
		m.max_hp = 550.0; m.hp = 550.0; m.dmg = 38.0; m.attack_range = 100.0 * SCALE
	else:
		m.max_hp = 300.0; m.hp = 300.0; m.dmg = 28.0
	units.append(m)
	add_effect("summon", pos, 28.0, kind)
	return m


func create_illusion(caster: Dictionary, pos: Vector2, duration: float, ratio: float, source_code: String) -> Dictionary:
	var ill = make_unit("illusion", int(caster.team), pos, caster.name + "·幻象")
	ill.code = source_code if not source_code.is_empty() else caster.code
	ill.life = duration
	ill.max_hp = maxf(60.0, float(caster.max_hp) * 0.5)
	ill.hp = ill.max_hp
	ill.dmg = float(caster.dmg) * ratio
	ill.speed = float(caster.speed)
	ill.attack_range = float(caster.attack_range)
	ill.attack_period = float(caster.attack_period)
	ill.skills = []
	ill.ranks = [0, 0, 0, 0]
	units.append(ill)
	add_effect("blink", pos, 24.0, "幻象")
	return ill


func place_trap(caster: Dictionary, pos: Vector2, rule: Dictionary, ops: Dictionary, rank: int) -> void:
	traps.append({"pos": pos, "team": int(caster.team), "src": caster.uid,
		"rule": rule, "ops": ops, "rank": rank, "left": 90.0})


func step(dt: float) -> void:
	if winner != "": return
	clock += dt
	if night_left > 0.0:
		night_left = maxf(0.0, night_left - dt)
	for i in range(2):
		if buyback_cd[i] > 0.0: buyback_cd[i] = maxf(0.0, buyback_cd[i] - dt)
	# Delayed spells
	for i in range(queued_spells.size() - 1, -1, -1):
		var q: Dictionary = queued_spells[i]
		if clock >= float(q.t):
			var c = unit_by_id(int(q.caster))
			if not c.is_empty() and bool(c.alive):
				engine.apply_delayed(self, c, q.rule, int(q.rank), q.aim, q.center)
			queued_spells.remove_at(i)
	# Status ticks for all active units
	for u in units:
		if not bool(u.get("alive", true)): continue
		SkillEngine.tick_status(self, u, dt)
		if bool(u.get("alive", true)) and float(u.channel_left) > 0.0:
			engine.tick_channel(self, u, dt)
		if not bool(u.get("alive", true)): continue
		u.attack_cd = maxf(0.0, float(u.attack_cd) - dt)
		for s in range(u.cast_cd.size()):
			u.cast_cd[s] = maxf(0.0, float(u.cast_cd[s]) - dt)
		u.hp = minf(float(u.max_hp), float(u.hp) + float(u.hp_regen) * dt)
		u.mp = minf(float(u.max_mp), float(u.mp) + float(u.mp_regen) * dt)
		if u.kind == "hero":
			if u.pos.distance_to(FOUNTAIN[int(u.team)]) < 300.0 * SCALE:
				u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.12 * dt)
				u.mp = minf(u.max_mp, u.mp + u.max_mp * 0.12 * dt)
			u.hp_snapshot = maxf(u.hp_snapshot, u.hp)
	# AI decisions
	brain.step(dt)
	# Unit actions
	for u in units:
		if not bool(u.get("alive", true)): continue
		if u.kind == "hero":
			_hero_step(u, dt)
		elif u.kind == "tower" or u.kind == "fountain":
			_structure_step(u, dt)
		elif u.kind == "creep" or u.kind == "neutral" or u.kind == "summon" or u.kind == "illusion" or u.kind == "roshan":
			_unit_step(u, dt)
	# Minion lifetimes and late effects
	for i in range(units.size() - 1, -1, -1):
		var u = units[i]
		if u.get("life", 0.0) > 0.0:
			u.life -= dt
			if u.life <= 0.0:
				u.hp = 0.0
				u.alive = false
				units.remove_at(i)
	# Respawns
	for h in heroes:
		if not bool(h.alive) and h.kind == "hero" and h.respawn > 0.0:
			h.respawn -= dt
			if h.respawn <= 0.0:
				h.alive = true
				h.hp = h.max_hp
				h.mp = h.max_mp
				h.pos = FOUNTAIN[int(h.team)]
				h.dots.clear()
				SkillEngine.clear_debuffs(h)
				record("%s 已在泉水复活" % h.name)
	# Traps
	for i in range(traps.size() - 1, -1, -1):
		var t: Dictionary = traps[i]
		t.left -= dt
		var hit = nearest_enemy(t.pos, int(t.team), 90.0 * SCALE)
		if not hit.is_empty():
			var c = unit_by_id(int(t.src))
			if not c.is_empty():
				engine._apply_unit_ops(self, c, hit, t.rule, t.ops, int(t.rank), 3.0, false)
			add_effect("spell", t.pos, 60.0, t.rule.name)
			record("%s 触发了「%s」" % [hit.name, t.rule.name])
			traps.remove_at(i)
		elif t.left <= 0.0:
			traps.remove_at(i)
	# Waves, camps, runes, roshan
	_world_step(dt)
	# Remove dead transient units (heroes and buildings persist for respawn / ruins)
	for i in range(units.size() - 1, -1, -1):
		var u = units[i]
		if not bool(u.get("alive", true)) and u.kind in ["creep", "neutral", "summon", "illusion", "courier", "roshan"]:
			units.remove_at(i)
			_uids.erase(u.uid)
	# Effects
	for i in range(effects.size() - 1, -1, -1):
		effects[i].life -= dt
		if effects[i].life <= 0.0: effects.remove_at(i)


func _world_step(dt: float) -> void:
	if next_wave <= 0.0:
		spawn_wave()
		next_wave = _wave_period
	else:
		next_wave -= dt
	if next_camp > 0.0:
		next_camp -= dt
		if next_camp <= 0.0:
			respawn_camps()
			next_camp = 60.0
	if next_rune > 0.0:
		next_rune -= dt
		if next_rune <= 0.0:
			var kinds = ["haste", "invisibility", "regeneration", "double_damage", "illusion"]
			for r in runes:
				r.kind = kinds[rng.randi_range(0, kinds.size() - 1)]
				r.left = 120.0
			record("河道神符已刷新")
			next_rune = 120.0
	for r in runes:
		if r.kind != "":
			r.left -= dt
			if r.left <= 0.0: r.kind = ""
			else:
				for h in heroes:
					if bool(h.alive) and h.pos.distance_to(r.pos) < 110.0 * SCALE:
						_apply_rune(h, r.kind)
						r.kind = ""
						break
	if not bool(roshan.get("alive", true)) and roshan.get("respawn", 0.0) > 0.0:
		roshan.respawn = maxf(0.0, roshan.respawn - dt)
		if roshan.respawn <= 0.0:
			roshan.alive = true
			roshan.hp = roshan.max_hp
			units.append(roshan)
			_uids[roshan.uid] = roshan
			record("肉山已重新刷新")


func _apply_rune(h: Dictionary, kind: String) -> void:
	if kind == "haste":
		h.buffs["ms"] = 150.0; h.buff_left["ms"] = 30.0
	elif kind == "double_damage":
		h.buffs["dmg"] = float(h.dmg); h.buff_left["dmg"] = 30.0
	elif kind == "regeneration":
		heal(h, h, h.max_hp, "恢复神符")
		h.mp = h.max_mp
	elif kind == "invisibility":
		h.stealth = 45.0
	elif kind == "illusion":
		for i in range(2):
			create_illusion(h, h.pos + Vector2(i * 20 - 10, 0), 40.0, 0.5, h.code)
	record("%s 拾取了神符：%s" % [h.name, kind])


func spawn_wave() -> void:
	wave_number += 1
	var creeps = Catalog.lane_creeps()
	for lane in LANES.keys():
		for team in [0, 1]:
			var path: Array = LANES[lane]
			var origin: Vector2 = path[0] * SCALE if team == 0 else path[path.size() - 1] * SCALE
			var kinds = ["melee", "melee", "melee", "ranged"]
			if wave_number % 3 == 0: kinds.append("siege")
			for i in range(kinds.size()):
				var k: String = kinds[i]
				var c: Dictionary = creeps[k]
				var u = make_unit("creep", team, origin + Vector2((i % 3 - 1) * 12, (i / 3) * 12), c.name)
				var scale: float = 1.0 + float(wave_number - 1) * float(c.hp_growth) / maxf(1.0, float(c.hp))
				u.max_hp = float(c.hp) * minf(2.4, scale)
				u.hp = u.max_hp
				u.dmg = ((float(c.damage_min) + float(c.damage_max)) * 0.5 + float(wave_number - 1) * float(c.damage_growth)) * 1.6
				u.armor = float(c.armor)
				u.attack_range = float(c.attack_range) * SCALE
				u.attack_period = float(c.attack_period)
				u.speed = float(c.speed) * SCALE
				u.radius = 10.0
				u.creep_type = k
				u.lane = lane
				u.waypoint = 1 if team == 0 else path.size() - 2
				u.gold_min = c.gold_min
				u.gold_max = c.gold_max
				u.xp_value = c.xp
				units.append(u)


func respawn_camps() -> void:
	var neutrals: Dictionary = Catalog.neutral_units()
	var ids: Array = neutrals.keys()
	for camp in camps:
		if not camp.units.is_empty(): continue
		var tier = 1 + int(rng.randf() * 3.0)
		var count = 2 + int(rng.randf() * 2.0)
		for i in range(count):
			var nid: String = String(ids[rng.randi_range(0, ids.size() - 1)])
			var rec: Dictionary = neutrals[nid]
			var st: Dictionary = rec.get("stats", {})
			var n = make_unit("neutral", -1, camp.pos + Vector2((i - 1) * 20, (i % 2) * 18), rec.family)
			n.code = nid
			n.max_hp = maxf(200.0, float(st.get("hp", 400)))
			n.hp = n.max_hp
			n.dmg = maxf(15.0, float(st.get("attack_base", 30)))
			n.attack_period = maxf(0.5, float(st.get("attack_period", 1.2)))
			n.attack_range = 120.0 * SCALE
			n.speed = 260.0 * SCALE
			n.gold_max = 40.0 + tier * 20.0
			n.xp_value = 50.0 + tier * 25.0
			n.camp_pos = camp.pos
			camp.units.append(n)
			units.append(n)


func _structure_step(u: Dictionary, dt: float) -> void:
	if u.attack_range <= 0.0: return
	u.attack_cd = maxf(0.0, float(u.attack_cd) - dt)
	if u.attack_cd > 0.0: return
	var foe = nearest_enemy(u.pos, int(u.team), u.attack_range + 20.0)
	if foe.is_empty(): return
	u.attack_cd = u.attack_period
	damage(u, foe, float(u.dmg), "physical", "")
	add_effect("bolt", foe.pos, 12.0, "")


func _hero_step(u: Dictionary, dt: float) -> void:
	if float(u.channel_left) > 0.0 or float(u.stun) > 0.0 or float(u.sleep) > 0.0 or float(u.hex) > 0.0:
		return
	# Damage-over-time from movement restrictions
	if float(u.rupture_left) > 0.0 and u.pos.distance_to(Vector2(u.get("leash_pos", u.pos))) > 35.0:
		damage(u, u, float(u.rupture) * dt, "pure", "割裂")
	# Auto attack and target acquisition
	var reach = float(u.attack_range) + float(u.buffs.get("range", 0.0))
	var victim: Dictionary = u.get("attack_target", {})
	if victim.is_empty() or not bool(victim.get("alive", true)) or victim.pos.distance_to(u.pos) > 420.0 * SCALE:
		victim = nearest_enemy(u.pos, int(u.team), maxf(reach + 30.0, 320.0 * SCALE))
		u.attack_target = victim
	if not victim.is_empty() and float(u.disarm) <= 0.0:
		var vdist: float = victim.pos.distance_to(u.pos)
		if vdist <= reach + float(victim.get("radius", 0.0)):
			if float(u.attack_cd) <= 0.0:
				_perform_attack(u, victim)
		elif not bool(u.player):
			# AI heroes chase their acquired target instead of stopping just outside melee range.
			u.order = "move"
			u.move_goal = victim.pos
	# Movement
	var goal: Vector2 = u.get("move_goal", u.pos)
	if String(u.get("order", "hold")) != "hold" and goal.distance_to(u.pos) > 6.0:
		var step_len = speed_of(u) * dt
		if float(u.root) <= 0.0 and float(u.leash_left) <= 0.0:
			var dir = (goal - u.pos).normalized()
			u.pos += dir * minf(step_len, goal.distance_to(u.pos))
			u.facing = dir
			if float(u.rupture_left) > 0.0:
				u.leash_pos = u.pos if float(u.leash_left) <= 0.0 else u.leash_pos
		if goal.distance_to(u.pos) <= 6.0:
			u.order = "hold"


func _unit_step(u: Dictionary, dt: float) -> void:
	if float(u.stun) > 0.0 or float(u.sleep) > 0.0 or float(u.hex) > 0.0 or float(u.root) > 0.0: return
	# Ward / tombstone / healing salve behaviour
	if u.get("heal_rate", 0.0) > 0.0:
		for ally in units_in_radius(u.pos, 350.0 * SCALE, int(u.team), true):
			if ally.kind == "hero": heal(u, ally, ally.max_hp * float(u.heal_rate) * dt, "治疗守卫")
		return
	var target: Dictionary = {}
	var aggro_range = 900.0 * SCALE if u.kind == "creep" else 700.0 * SCALE
	if u.kind == "neutral" and u.has("camp_pos"):
		var cp: Vector2 = u.camp_pos
		if u.pos.distance_to(cp) > 450.0 * SCALE:
			u.order = "move"
			u.move_goal = cp
	target = nearest_enemy(u.pos, int(u.team), aggro_range)
	if u.kind == "creep":
		# Follow lane waypoints unless an enemy is close
		var path: Array = LANES.get(u.lane, LANES.mid)
		var wp = int(u.waypoint)
		if wp < 0: wp = path.size() - 1
		var dest: Vector2 = path[wp] * SCALE
		if u.pos.distance_to(dest) < 140.0 * SCALE:
			wp += 1 if int(u.team) == 0 else -1
			if wp < 0 or wp >= path.size():
				# Reached enemy base area
				var base_target = _find_base_or_rax((1 if int(u.team) == 0 else 0), u.lane)
				if not base_target.is_empty():
					target = base_target
				wp = clampi(wp, 0, path.size() - 1)
			u.waypoint = wp
			dest = path[wp] * SCALE
		if target.is_empty():
			u.order = "move"
			u.move_goal = dest
		else:
			u.order = "attack"
	elif u.kind == "summon" or u.kind == "illusion":
		if target.is_empty() and u.pos.distance_to(Vector2(u.get("summon_goal", u.pos))) > 30.0:
			u.order = "move"
			u.move_goal = u.summon_goal
		else:
			u.order = "attack" if not target.is_empty() else "hold"
	elif u.kind == "roshan":
		u.order = "hold"

	var reach = float(u.attack_range)
	if not target.is_empty():
		var d = u.pos.distance_to(target.pos)
		if d > reach + float(target.get("radius", 0.0)):
			u.order = "move"
			u.move_goal = target.pos
		else:
			u.order = "attack"
			if float(u.attack_cd) <= 0.0:
				_perform_attack(u, target)
	if String(u.get("order", "hold")) == "move" and float(u.root) <= 0.0:
		var g: Vector2 = u.move_goal
		var dir = (g - u.pos)
		if dir.length() > 4.0:
			dir = dir.normalized()
			u.pos += dir * minf(speed_of(u) * dt, g.distance_to(u.pos))
			u.facing = dir


func _find_base_or_rax(enemy_team: int, _lane: String) -> Dictionary:
	for s in structures:
		if int(s.team) == enemy_team and bool(s.alive) and s.kind == "rax":
			return s
	for s in structures:
		if int(s.team) == enemy_team and bool(s.alive) and s.kind == "base":
			return s
	return {}


func _perform_attack(u: Dictionary, victim: Dictionary) -> void:
	u.attack_cd = float(u.attack_period)
	u.facing = (victim.pos - u.pos).normalized()
	var dmg = float(u.dmg) + float(u.buffs.get("dmg", 0.0))
	if u.kind == "hero":
		dmg += float(u.souls) * 3.0
		dmg += float(u.orb_dmg) * 3.0
	if float(u.blind) > 0.0 and rng.randf() < float(u.blind):
		if u.kind == "hero": record("%s 的攻击落空" % u.name)
		return
	var base = dmg
	# Hero passives / on-hit effects
	if u.kind == "hero":
		engine.on_attack(self, u, victim, base)
	# Crit from transformation / buffs
	var crit_mult = float(u.buffs.get("crit", 0.0))
	var crit_chance = maxf(float(u.get("crit_chance", 0.0)), 0.2 if crit_mult > 0.0 else 0.0)
	if crit_mult > 0.0 and rng.randf() < crit_chance:
		base *= crit_mult
		damage(u, victim, base, "physical", "暴击")
	else:
		damage(u, victim, base, "physical", "")
	# Lifesteal
	var ls = maxf(float(u.buffs.get("lifesteal", 0.0)), float(u.buffs.get("leech", 0.0)))
	if ls > 0.0:
		heal(u, u, base * ls, "吸血")
	add_effect("hit", victim.pos, 12.0, "")


func speed_of(u: Dictionary) -> float:
	var ms = float(u.speed) + float(u.buffs.get("ms", 0.0))
	ms *= 1.0 - clampf(float(u.slow), 0.0, 0.8)
	return maxf(12.0, ms)


## Player-facing commands
func learn_skill(u: Dictionary, slot: int) -> bool:
	if u.kind != "hero" or slot < 0 or slot >= u.skills.size(): return false
	if u.skill_points <= 0: return false
	var current = int(u.ranks[slot])
	var max_lv = 4 if slot < 3 else 3
	if current >= max_lv: return false
	if slot == 3 and int(u.level) < 6: return false
	u.ranks[slot] = current + 1
	u.skill_points -= 1
	record("%s 学会了「%s」第 %d 级" % [u.name, u.skills[slot].name, current + 1])
	return true


func cast_player_skill(slot: int, aim: Vector2, target: Dictionary = {}) -> bool:
	if not player_hero.is_empty() and bool(player_hero.alive):
		return engine.cast(self, player_hero, slot, aim, target)
	return false


func order_player(pos: Vector2) -> void:
	if player_hero.is_empty() or not bool(player_hero.alive): return
	player_hero.order = "move"
	player_hero.move_goal = pos
	player_hero.last_aim = pos


func buy_item_for(u: Dictionary, index: int) -> bool:
	if u.is_empty() or index < 0 or index >= Shop.ITEMS.size(): return false
	var q = Shop.quote(u.bag, index)
	if q.is_empty() or not bool(q.available) or not bool(q.fits): return false
	if int(u.gold) < int(q.price): return false
	u.bag.assign(q.bag)
	u.gold = int(u.gold) - int(q.price)
	refresh_stats(u)
	return true


func sell_item_for(u: Dictionary, slot: int) -> bool:
	if u.is_empty() or slot < 0 or slot >= u.bag.size(): return false
	var idx = int(u.bag[slot])
	u.bag.remove_at(slot)
	u.gold += int(Shop.ITEMS[idx].price * 0.5)
	refresh_stats(u)
	return true


func refresh_stats(u: Dictionary) -> void:
	if u.kind != "hero": return
	var old_hp_ratio = float(u.hp) / maxf(1.0, float(u.max_hp))
	var old_mp_ratio = float(u.mp) / maxf(1.0, float(u.max_mp))
	var add = {"str": 0.0, "agi": 0.0, "intel": 0.0, "dmg": 0.0, "armor": 0.0,
		"speed": 0.0, "ias": 0.0, "hp": 0.0, "mp": 0.0, "hp_regen": 0.0,
		"regen": 0.0, "leech": 0.0, "magic_resist": 0.0, "evasion": 0.0,
		"crit": 0.0, "crit_chance": 0.0, "spell": 0.0, "speed_pct": 0.0, "mana_pct": 0.0}
	for idx in u.bag:
		var item: Dictionary = Shop.ITEMS[int(idx)]
		for k in item.get("mods", {}).keys():
			if add.has(k): add[k] += float(item.mods[k])
	u.str = float(u.str) + add.str - float(u.get("item_str", 0.0))
	u.agi = float(u.agi) + add.agi - float(u.get("item_agi", 0.0))
	u.int = float(u.int) + add.intel - float(u.get("item_int", 0.0))
	u.item_str = add.str
	u.item_agi = add.agi
	u.item_int = add.intel
	u.max_hp = 150.0 + u.str * 19.0 + add.hp
	u.max_mp = (u.int * 13.0 + add.mp) * (1.0 + add.mana_pct)
	u.hp = minf(u.max_hp, u.max_hp * old_hp_ratio)
	u.mp = minf(u.max_mp, u.max_mp * old_mp_ratio)
	u.hp_regen = float(u.base_hp_regen) + u.str * 0.03 + add.hp_regen + add.regen
	u.mp_regen = 0.6 + u.int * 0.04 + add.regen
	u.dmg = float(u.base_dmg) + (u.str if bool(u.melee) else u.agi) + add.dmg
	u.armor = float(u.base_armor) + u.agi * 0.14 + add.armor
	u.speed = float(u.base_speed) + add.speed * (1.0 + add.speed_pct)
	u.attack_period = maxf(0.35, float(u.base_period) / (1.0 + add.ias / 100.0))
	u.mr = clampf(0.25 + add.magic_resist, 0.0, 0.85)
	u.buffs["leech"] = add.leech
	u.buff_left["leech"] = 99999.0
	u.buffs["evasion"] = add.evasion
	u.buff_left["evasion"] = 99999.0
	u.buffs["crit"] = add.crit
	u.buff_left["crit"] = 99999.0
	u.crit_chance = maxf(0.0, add.crit_chance)
	u.spell_amp = add.spell
	u.net_worth = float(u.gold)


func buy_item(index: int) -> bool:
	if player_hero.is_empty(): return false
	var ok = buy_item_for(player_hero, index)
	if ok:
		record("%s 购买了 %s" % [player_hero.name, Shop.ITEMS[index].name])
	return ok


func sell_item(slot: int) -> bool:
	if player_hero.is_empty(): return false
	return sell_item_for(player_hero, slot)


func buyback_price(u: Dictionary) -> int:
	return 200 + int(u.level) * 35


func buyback() -> bool:
	var u = player_hero
	if u.is_empty() or bool(u.alive) or buyback_cd[int(u.team)] > 0.0: return false
	var price = buyback_price(u)
	if int(u.gold) < price: return false
	u.gold -= price
	u.alive = true
	u.hp = u.max_hp * 0.8
	u.mp = u.max_mp * 0.8
	u.pos = FOUNTAIN[int(u.team)]
	u.respawn = 0.0
	buyback_cd[int(u.team)] = 300.0
	SkillEngine.clear_debuffs(u)
	record("%s 买活" % u.name)
	return true
