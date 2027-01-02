extends "res://scenes/rpg/survival/battle.gd"
## Isolated Demo Scene 2 battle simulation:
## - 3-hero Lv.16 Axe / Sniper / Warlock squad with ALL skills & 6 interactive items each
## - Densely placed interactive targets, chests, ground loot, trees, campfire right around spawn
## - Live toggles for unit collision, stun injection, half-HP injection, and bespoke RogueVFX cues

const PauseOrders = preload("res://prototypes/pause_lab/pause_orders.gd")
const RBook = preload("res://scenes/rpg/survival/rogue_book.gd")

var disable_unit_collision := true


class PauseMagic extends "res://scenes/rpg/survival/rogue_magic.gd":
	func release(a, id: int, victim: Dictionary) -> void:
		var b = a.team()
		var h: Dictionary = a.hero
		var before_pos: Vector2 = h.pos
		var victim_hp_before: float = victim.get("hp", 0.0) if not victim.is_empty() else 0.0
		super(a, id, victim)
		var row: Dictionary = h.build.skill_rows[id]
		match id:
			R.CALL:
				a.cue.emit("call", h.pos, h.pos, row.radius)
			R.BLINK:
				a.cue.emit("blink", h.pos, before_pos, 0.0)
			R.SEAL:
				if not victim.is_empty():
					a.cue.emit("seal", victim.pos, h.pos, 0.0)
			R.VACUUM:
				a.cue.emit("vacuum", h.aim, h.pos, row.radius)
			R.POLARITY:
				a.cue.emit("polarity", h.pos + h.dir * 40.0, h.pos, row.radius)
			R.GUSH:
				if not victim.is_empty():
					a.cue.emit("gush", victim.pos, h.pos, 0.0)
			R.CULL:
				if not victim.is_empty():
					var killed: bool = victim_hp_before > 0.0 and victim.hp <= 0.0
					a.cue.emit("cull_kill" if killed else "cull_hit", victim.pos, h.pos, 0.0)
			R.WOLVES:
				a.cue.emit("wolves", h.pos, h.pos, 0.0)
			R.BLOODLUST:
				var rec: Dictionary = b.members.get(h.get("recipient", -1), h)
				a.cue.emit("bloodlust", rec.pos, h.pos, 0.0)
			R.TRANCE:
				for ally in b.command_units():
					if ally.hp > 0:
						a.cue.emit("trance", ally.pos, h.pos, 0.0)
			R.ANGEL:
				for ally in b.command_units():
					if ally.hp > 0:
						a.cue.emit("angel", ally.pos, h.pos, 0.0)
		var field_rank: int = h.build.skill_rank(R.STATIC_FIELD)
		if field_rank > 0:
			a.cue.emit("static_field", h.pos, h.pos, 1200.0 * SCALE)
			for u in _around(a, h.pos, 1200.0 * SCALE):
				if b._by_squad[u.squad_id].active:
					a.cue.emit("static_spark", u.pos, h.pos, 0.0)

	func transfer(a, u: Dictionary, amount: float) -> void:
		super(a, u, amount)
		if amount <= 10.0 or amount >= 6000.0:
			return
		for link in bonds:
			if a.clock >= link.until or u.id not in link.ids:
				continue
			for id in link.ids:
				if id == u.id:
					continue
				var other: Dictionary = a.enemy(id)
				if not other.is_empty() and other.hp > 0:
					a.cue.emit("bond_pulse", other.pos, u.pos, amount * 0.25)

	func counter(a) -> void:
		var h: Dictionary = a.hero
		var prev_at: float = h.get("helix_at", 0.0)
		super(a)
		if h.get("helix_at", 0.0) > prev_at:
			a.cue.emit("helix", h.pos, h.pos, 300.0 * SCALE)

	func attack(a, u: Dictionary, headshot: int) -> void:
		var prev_daze: float = u.get("dazed_until", 0.0)
		super(a, u, headshot)
		if u.get("dazed_until", 0.0) > prev_daze:
			a.cue.emit("headshot", u.pos, a.hero.pos, 0.0)

	func _resolve(a, e: Dictionary, target: Dictionary) -> void:
		var eid: int = e.id
		var from_p: Vector2 = e.from
		super(a, e, target)
		if target.is_empty():
			return
		match eid:
			R.ARC:
				a.cue.emit("arc_bolt", target.pos, from_p, 0.0)
			R.CASK:
				a.cue.emit("cask_hit", target.pos, from_p, 0.0)
			R.STORM:
				a.cue.emit("storm_hit", target.pos, from_p, R.rows()[R.STORM].radius)


func _init(seed_value := 683) -> void:
	super(seed_value, false, 3, ROGUE)
	rogue_magic = PauseMagic.new()
	next_boss_at = 99999.0 # Sandbox mode: no surprise 3-min pursuer timer
	_equip_sandbox_squad()
	_populate_sandbox_objects()
	phase = "fight"
	exploration.update(self)


func _setup_world() -> void:
	wilds.camp = {"members": [], "active": false, "state": "idle", "home": SPAWN}
	# Compact, clean interactive arena around SPAWN
	obstacles = [
		{"pos": SPAWN + Vector2(-95, -135), "kind": "tree", "radius": 34.0},
		{"pos": SPAWN + Vector2(-175, -125), "kind": "tree", "radius": 34.0},
		{"pos": SPAWN + Vector2(80, -140), "kind": "rock", "radius": 36.0},
		{"pos": SPAWN + Vector2(105, 130), "kind": "tree", "radius": 34.0},
		{"pos": SPAWN + Vector2(-240, 110), "kind": "rock", "radius": 38.0},
		{"pos": SPAWN + Vector2(360, -85), "kind": "tree", "radius": 34.0},
		{"pos": SPAWN + Vector2(360, 85), "kind": "tree", "radius": 34.0},
	]
	exploration.init_fog()
	# Reveal the entire interactive sandbox area immediately so everything is visible & clickable!
	for ox in [-360, 0, 360]:
		for oy in [-240, 0, 240]:
			exploration._reveal(SPAWN + Vector2(ox, oy), Exploration.SIGHT)


func _equip_sandbox_squad() -> void:
	var builds := [
		# F1 Axe: Call, Blink, Polarity, Cull | Helix, Dragon Blood
		{
			"slots": [RBook.CALL, RBook.BLINK, RBook.POLARITY, RBook.CULL, RBook.HELIX, RBook.BLOOD],
			"gear": [192, 107, 35, 95, 163, 179], # Blink, Mekansm, BKB, Blade Mail, Shiva, Drum
			"hp_ratio": 0.65, "mp_ratio": 0.78,
		},
		# F2 Sniper: Shrapnel, Storm Bolt, Vacuum, Assassinate | Headshot, Take Aim
		{
			"slots": [RBook.SHRAPNEL, RBook.STORM, RBook.VACUUM, RBook.ASSASSINATE, RBook.HEADSHOT, RBook.AIM],
			"gear": [169, 115, 165, 122, 102, 200], # Force Staff, Manta, Orchid, Dagon5, MoM, Ward
			"hp_ratio": 0.85, "mp_ratio": 0.90,
		},
		# F3 Warlock: Fatal Bonds, Arc Lightning, Shadow Word, Chaotic Offering | Static Field, Brilliance
		{
			"slots": [RBook.BONDS, RBook.ARC, RBook.WORD, RBook.OFFERING, RBook.STATIC_FIELD, RBook.BRILLIANCE],
			"gear": [104, 146, 78, 183, 144, 203], # Eul's, Hex, Arcane Boots, Atos, Refresher, Smoke
			"hp_ratio": 0.80, "mp_ratio": 0.85,
		},
	]
	for i in party.size():
		var h: Dictionary = party[i]
		var a = actors[i]
		var l = a.loadout
		l.level = 16
		l.xp = l.Lane.EXPERIENCE.total_xp[15]
		l.gold = 15000
		# Unlock ALL 30 skills in library (K) at max rank so user can freely swap & test!
		l.known.clear()
		for sid in range(RBook.CALL, RBook.END):
			l.known[sid] = 3 if sid >= RBook.CULL else 4
		for s_idx in 6:
			l.slots[s_idx] = builds[i].slots[s_idx]
		l.sync_skills()
		# Clear starter items and equip 6 rich interactive items
		for g_idx in 6:
			l._put(g_idx, {})
		for g_idx in 6:
			l.claim(builds[i].gear[g_idx], g_idx)
		l.potions.assign([5, 5])
		a.skill_changed()
		a.refresh_equipment()
		h.hp = roundf(h.max_hp * builds[i].hp_ratio)
		h.mp = roundf(h.max_mp * builds[i].mp_ratio)
		h.ammo = 3
		h.pos = SPAWN + [Vector2(20, 0), Vector2(-36, -42), Vector2(-36, 42)][i]
		a.destination = h.pos
		a.project_order()
	# Put extra fun gear in shared stash for B / G / drag-drop testing
	var stash_owner = party[0].build
	stash_owner.bag.clear()
	for extra_id in [30, 154, 136, 134, 204, 42]:
		stash_owner.claim(extra_id, -1)
	growth.choices.clear()
	growth.pending.clear()


func _populate_sandbox_objects() -> void:
	# 1) East cluster: Melee brawlers to test Axe Call + Counter Helix + Shrapnel + Bonds + Vacuum
	# Placed just outside spawn ALERT_RANGE so player starts calm and engages on demand!
	var g1 := _create_squad(SPAWN + Vector2(248, -5), 6, false, "GGGG", true)
	for idx in g1.members.size():
		var u: Dictionary = g1.members[idx]
		u.name = "演练盾卫 %d" % (idx + 1)
		u.max_hp = 1400.0
		u.hp = 1400.0
		u.dmg = 22.0 # Gentle damage so Axe can tank and spin repeatedly
		u.period = 0.85 # Fast attacks to trigger Counter Helix often!
		u.special = ""
		u.pos = g1.home + [Vector2(-15, -36), Vector2(-15, 36), Vector2(28, -18), Vector2(28, 22)][idx]
		u.home = u.pos

	# 2) North-East: Centaur Khan (War Stomp Stun!) + Troll Priest (Interruptible Heal!)
	var g2 := _create_squad(SPAWN + Vector2(185, -175), 8, false, "GG", true)
	camps.configure(self, g2, [Camps.KHAN, Camps.PRIEST], "")
	g2.members[0].pos = g2.home + Vector2(-22, 10)
	g2.members[1].pos = g2.home + Vector2(36, -15)
	g2.members[0].home = g2.members[0].pos
	g2.members[1].home = g2.members[1].pos
	g2.members[0].hp = g2.members[0].max_hp * 0.72 # So Priest immediately wants to heal when engaged!

	# 3) South-East: Low-HP Cull Target + Magic-Immune Black Dragon + Sand King Hero Guard
	var g3 := _create_squad(SPAWN + Vector2(205, 165), 11, false, "GGG", true)
	camps.configure(self, g3, ["U00K", "black_dragon", Camps.COURSER], "")
	g3.members[0].pos = g3.home + Vector2(20, 26)
	g3.members[1].pos = g3.home + Vector2(46, -24)
	g3.members[2].pos = g3.home + Vector2(-28, -6)
	g3.members[2].name = "残血斩杀靶 (淘汰之刃)"
	g3.members[2].hp = 310.0 # Under Cull Lv.3 threshold (400)!
	for u in g3.members:
		u.home = u.pos

	# 4) West: 2 Treasure Chests (Ordinary + Boss) + 4 Ground Items for pickup / drag-drop / pause queue testing
	chests.clear()
	chests.append({"id": 901, "pos": SPAWN + Vector2(-140, -52), "tier": 1, "level": 12, "squad_id": -1, "boss": false})
	chests.append({"id": 902, "pos": SPAWN + Vector2(-140, 32), "tier": 3, "level": 16, "squad_id": -1, "boss": true})
	loot.ground.clear()
	var drops := [
		[42, Vector2(-195, -28), 1],  # 锁子甲
		[62, Vector2(-195, 20), 2],   # 活力之球
		[60, Vector2(-245, -18), 3],  # 圣者遗物
		[204, Vector2(-245, 30), 3],  # 奶酪
	]
	for d in drops:
		party[0].build.claim(d[0], -1)
		var piece: Dictionary = party[0].build.bag.pop_back()
		loot.ground.append({"id": loot._next_drop, "pos": SPAWN + d[1], "piece": piece, "tier": d[2]})
		loot._next_drop -= 1


func _separate() -> void:
	if disable_unit_collision:
		return
	var saved := rogue
	rogue = false
	super()
	rogue = saved


func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	if allow_stunned_queue and h.stun > 0.0:
		# Temporarily evaluate legality as if stun has just expired so player can
		# pre-queue post-stun actions during tactical pause!
		var saved_stun: float = h.stun
		h.stun = 0.0
		var ok := super(h, action, point, victim)
		h.stun = saved_stun
		return ok
	return super(h, action, point, victim)


func trigger_demo_helix() -> void:
	var a = actors[0]
	var h: Dictionary = a.hero
	if h.hp <= 0:
		return
	h.helix_at = 0.0
	for u in enemies:
		if u.hp > 0 and u.pos.distance_to(h.pos) <= 300.0 * RBook.SCALE:
			a.deal(u, 205.0, "physical")
	a.cue.emit("helix", h.pos, h.pos, 300.0 * RBook.SCALE)
	notice.emit("演示触发：斧王 反击螺旋（300u 物理旋斩）")


func debug_stun_axe() -> void:
	var h: Dictionary = party[0]
	if h.hp <= 0:
		return
	actors[0].stop()
	Core.extend_status(h, "stun", 1.5)
	notice.emit("已对 F1 斧王施加 1.5 秒眩晕 · 请按空格暂停并给他预排解控指令！")


func debug_half_hp() -> void:
	for h in party:
		if h.hp > 0:
			h.hp = maxf(60.0, roundf(h.max_hp * 0.45))
			h.mp = maxf(80.0, roundf(h.max_mp * 0.55))
	notice.emit("全队已降至 45% 血量 / 55% 法力 · 可测试暂停喝药(D/T)、梅肯(X)、暗言术(F3→E)！")
