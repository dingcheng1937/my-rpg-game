extends RefCounted

## Spawns multi-unit 6.83d encounters and runs enemy creep + hero boss AI inside field.gd.
const Data := preload("res://scenes/hero_lab/encounter_data.gd")
const Gear := preload("res://scenes/hero_lab/gear.gd")
const Book := preload("res://scenes/hero_lab/book.gd")
const FIRE := Color("ff8c55")
const GOLD := Color("ffd671")
const HEAL := Color("72e5aa")
const ICE := Color("73dbff")


static func pick_boss(pool_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = Data.MID_BOSSES if pool_name == "mid" else (
		Data.HIGH_BOSSES if pool_name == "high" else Data.FINAL_BOSSES)
	return pool[rng.randi() % pool.size()].duplicate(true)


static func spawn_encounter(f, stage_idx: int, rng: RandomNumberGenerator, hero_hp_ratio := 1.0, hero_mp_ratio := 1.0) -> Dictionary:
	var st: Dictionary = Data.STAGES[clampi(stage_idx, 0, Data.STAGES.size() - 1)]
	var has_boss: bool = st.has("boss_pool")
	var boss_spec: Dictionary = pick_boss(st.boss_pool, rng) if has_boss else {}
	f.pack = false
	f.immune = false
	f.counter = true
	f.night = (stage_idx == 4 or stage_idx == 7)
	f.distance = 520
	if has_boss:
		f.target_code = boss_spec.code
	else:
		f.target_code = "H000"
	f.reset(520)
	f.encounter_mode = true
	f.hero.hp = clampf(f.hero.max_hp * hero_hp_ratio, maxf(1.0, f.hero.max_hp * 0.25), f.hero.max_hp)
	f.hero.mp = clampf(f.hero.max_mp * hero_mp_ratio, 0.0, f.hero.max_mp)
	f.state.encounter = {
		"stage": stage_idx, "name": st.name, "kind": st.kind, "hint": st.hint,
		"kills": 0, "gold": 0, "xp": 0, "boss_title": boss_spec.get("title", ""),
		"ai_next": 0.45, "spell_casts": 0, "item_uses": 0,
	}

	# Configure primary target (boss hero OR first creep)
	var creeps: Array = st.creeps
	if has_boss:
		# Replace dummy with real boss level + items + opponent skill runner
		var lv: int = int(boss_spec.lv)
		var b_ranks: Array = Book.ranks(boss_spec.code, lv)
		var b_staff: bool = "scepter" in boss_spec.get("items", [])
		var b_base: Dictionary = Book.stats(boss_spec.code, lv, b_ranks, b_staff, 0)
		f.dummy.level = lv
		f.dummy.base = b_base
		f.dummy.max_hp = float(b_base.hp)
		f.dummy.hp = f.dummy.max_hp
		f.dummy.max_mp = float(b_base.mp)
		f.dummy.mp = f.dummy.max_mp
		f.dummy.armor = float(b_base.armor)
		f.dummy.name = boss_spec.title
		f.dummy.pos = Vector2(520, 0)
		f.dummy.gold_bounty = 260 + 40 * lv
		f.dummy.xp_bounty = 240 + 45 * lv
		f.dummy.is_boss = true
		var opp = f.prepare_opponent()
		opp.scepter = b_staff
		opp.refresh_commands()
		for item_id in boss_spec.get("items", []):
			Gear.equip(f, item_id, f.dummy, false)
		if boss_spec.has("souls") and boss_spec.code == "Nfir":
			opp.Kits.set_souls(opp, int(boss_spec.souls))
		_spawn_creeps(f, creeps, Vector2(460, 0), 0)
	else:
		# Turn dummy into the lead creep so single-target defaults aim cleanly at a real enemy
		var lead_id: String = creeps[0]
		_apply_creep_stats(f, f.dummy, lead_id, Vector2(460, 0))
		_spawn_creeps(f, creeps, Vector2(490, 0), 1)
	return f.state.encounter


static func _apply_creep_stats(f, u: Dictionary, creep_id: String, pos: Vector2) -> void:
	var c: Dictionary = Data.CREEPS[creep_id]
	u.name = c.name
	u.creep_id = creep_id
	u.kind = "野怪"
	u.player = false
	u.pos = pos
	u.max_hp = float(c.hp)
	u.hp = float(c.hp)
	u.max_mp = 300.0
	u.mp = 300.0
	u.armor = float(c.armor)
	u.resist = float(c.resist)
	u.base.low = float(c.dmg)
	u.base.high = float(c.dmg)
	u.base.reach = float(c.reach)
	u.base.bat = float(c.bat)
	u.base.agi = 0
	u.base.speed = float(c.speed)
	u.ready = 0.75
	u.until = 0.0
	u.auto = true
	u.gold_bounty = int(c.gold)
	u.xp_bounty = int(c.xp)
	u.spell_cd_until = 1.5
	u.casting_until = 0.0
	if c.get("immune", false):
		f.buff(u, "魔免", 99999.0, {}, 0)


static func _spawn_creeps(f, creep_ids: Array, center: Vector2, start_idx: int) -> void:
	var count := creep_ids.size() - start_idx
	for k in count:
		var cid: String = creep_ids[start_idx + k]
		var c: Dictionary = Data.CREEPS[cid]
		var y_off: float = (float(k) - float(count - 1) * 0.5) * 120.0
		var x_off: float = 110.0 if float(c.reach) >= 300.0 else -30.0
		var u: Dictionary = f.summon(c.name, 1, center + Vector2(x_off, y_off), float(c.hp), float(c.dmg), 99999.0, float(c.reach), float(c.bat))
		_apply_creep_stats(f, u, cid, center + Vector2(x_off, y_off))


static func living_enemies(f) -> Array:
	var out := []
	for u in f.units:
		if u.team == 1 and f.alive(u):
			out.append(u)
	return out


static func on_unit_death(f, v: Dictionary, _source: Dictionary) -> void:
	if not f.encounter_mode or not f.state.has("encounter"): return
	if v.team != 1: return
	var enc: Dictionary = f.state.encounter
	enc.kills = int(enc.kills) + 1
	enc.gold = int(enc.gold) + int(v.get("gold_bounty", 35))
	enc.xp = int(enc.xp) + int(v.get("xp_bounty", 45))
	# Keep dummy pointing to a living enemy so default cast/attack targets never go stale
	if v == f.dummy:
		var foes := living_enemies(f)
		if not foes.is_empty():
			f.dummy = foes[0]


static func step_ai(f) -> void:
	if not f.encounter_mode or not f.state.has("encounter"): return
	if not f.alive(f.hero): return
	var enc: Dictionary = f.state.encounter

	# 1. Soft separation between living enemies so AoE and clicking stay readable
	if f.ticks % 6 == 0:
		var foes := living_enemies(f)
		for i in foes.size():
			var a: Dictionary = foes[i]
			for j in range(i + 1, foes.size()):
				var b: Dictionary = foes[j]
				var d := Vector2(a.pos).distance_to(Vector2(b.pos))
				if d < 62.0:
					var push: Vector2 = (Vector2(a.pos) - Vector2(b.pos)).normalized() if d > 0.01 else Vector2(0, 1)
					a.pos = Vector2(a.pos) + push * 6.0
					b.pos = Vector2(b.pos) - push * 6.0

	# 2. Creep auras & active spells (evaluated every 10 ticks)
	if f.ticks % 10 == 0:
		for u in living_enemies(f):
			var cid: String = str(u.get("creep_id", ""))
			if cid == "" or not Data.CREEPS.has(cid): continue
			var c: Dictionary = Data.CREEPS[cid]
			if c.get("aura", "") == "speed":
				for ally in f.around(u.pos, 750.0, 1):
					f.buff(ally, "长官加速", 0.3, {"move": 0.12})
			elif c.get("aura", "") == "armor":
				for ally in f.around(u.pos, 750.0, 1):
					f.buff(ally, "枭兽护甲", 0.3, {"armor": 3.0})
			if c.has("spell") and not f.disabled(u) and not f.silenced(u) and f.clock >= float(u.get("spell_cd_until", 0.0)):
				_try_creep_spell(f, u, c)

	# 3. Hero boss AI (casts real 6.83d spells and active items via Secondary/Gear)
	if f.opponent and f.alive(f.dummy) and f.dummy.get("is_boss", false) and f.clock >= float(enc.ai_next):
		enc.ai_next = f.clock + 0.55
		_step_boss_ai(f)


static func _try_creep_spell(f, u: Dictionary, c: Dictionary) -> void:
	var sp: String = c.spell
	var windup: float = float(c.windup)
	var cd: float = float(c.cd)
	var h: Dictionary = f.hero
	match sp:
		"heal":
			var hurt := {}
			var lowest := 0.88
			for ally in f.around(u.pos, 550.0, 1):
				var r := float(ally.hp) / maxf(1.0, float(ally.max_hp))
				if r < lowest:
					lowest = r
					hurt = ally
			if hurt.is_empty(): return
			u.spell_cd_until = f.clock + cd
			f.fx("warn", u.pos, u.pos, 70, HEAL, windup)
			f.note("%s 开始吟唱治疗…" % u.name, HEAL)
			f.after(windup, func(g):
				if g.alive(u) and not g.disabled(u) and not g.silenced(u) and g.alive(hurt):
					g.heal(hurt, 140.0, false)
					g.fx("ring", hurt.pos, hurt.pos, 90, HEAL, 0.35)
			)
		"stomp":
			if Vector2(u.pos).distance_to(Vector2(h.pos)) > 230.0: return
			u.spell_cd_until = f.clock + cd
			var at: Vector2 = u.pos
			f.fx("warn", at, at, 250.0, FIRE, windup)
			f.note("%s 蓄力战争践踏！" % u.name, FIRE)
			f.after(windup, func(g):
				if g.alive(u) and not g.disabled(u) and not g.silenced(u):
					g.fx("ring", at, at, 250.0, FIRE, 0.4)
					for foe in g.around(at, 250.0, 0):
						g.hit(foe, 75.0, "战争践踏", 0, u)
						g.disable(foe, 1.5, "眩晕")
			)
		"clap":
			if Vector2(u.pos).distance_to(Vector2(h.pos)) > 250.0: return
			u.spell_cd_until = f.clock + cd
			var at: Vector2 = u.pos
			f.fx("warn", at, at, 280.0, GOLD, windup)
			f.note("%s 准备雷霆一击！" % u.name, GOLD)
			f.after(windup, func(g):
				if g.alive(u) and not g.disabled(u) and not g.silenced(u):
					g.fx("ring", at, at, 280.0, GOLD, 0.4)
					for foe in g.around(at, 280.0, 0):
						g.hit(foe, 150.0, "雷霆一击", 0, u)
						if not g.has(foe, "魔免"):
							g.buff(foe, "雷霆减速", 3.0, {"move": -0.25, "ias": -25.0})
			)
		"shockwave":
			var dist := Vector2(u.pos).distance_to(Vector2(h.pos))
			if dist > 750.0: return
			u.spell_cd_until = f.clock + cd
			var dir: Vector2 = (Vector2(h.pos) - Vector2(u.pos)).normalized()
			var origin: Vector2 = u.pos
			f.fx("warn", origin + dir * 220.0, origin + dir * 220.0, 120.0, ICE, windup)
			f.after(windup, func(g):
				if g.alive(u) and not g.disabled(u) and not g.silenced(u):
					g.fx("wave", origin, origin + dir * 800.0, 180.0, ICE, 0.65)
					for foe in g.around(origin, 850.0, 0):
						var proj: float = clampf((Vector2(foe.pos) - origin).dot(dir), 0.0, 800.0)
						var close: Vector2 = origin + dir * proj
						if Vector2(foe.pos).distance_to(close) <= 185.0:
							g.hit(foe, 125.0, "萨特冲击波", 0, u)
			)
		"fireball":
			var dist := Vector2(u.pos).distance_to(Vector2(h.pos))
			if dist > 650.0: return
			u.spell_cd_until = f.clock + cd
			var target_pt: Vector2 = h.pos
			f.fx("warn", target_pt, target_pt, 240.0, FIRE, windup)
			f.note("远古黑龙吐息火球！", FIRE)
			f.after(windup, func(g):
				if g.alive(u) and not g.disabled(u):
					g.fx("ring", target_pt, target_pt, 240.0, FIRE, 0.5)
					for foe in g.around(target_pt, 240.0, 0):
						g.hit(foe, 140.0, "黑龙火球", 0, u)
			)


static func _step_boss_ai(f) -> void:
	var boss: Dictionary = f.dummy
	var h: Dictionary = f.hero
	if f.disabled(boss) or not f.opponent.action.is_empty(): return
	if float(f.opponent.state.get("channel_until", 0.0)) > f.clock: return
	var dist := Vector2(boss.pos).distance_to(Vector2(h.pos))
	var hp_ratio := float(boss.hp) / maxf(1.0, float(boss.max_hp))

	# 1. Try boss active items first when conditions match
	var items: Array = boss.get("items", [])
	for i in items.size():
		var s: Dictionary = items[i]
		if Gear.remaining(f, s) > f.EPS: continue
		if s.id == "bkb" and hp_ratio < 0.72:
			if Gear.use_item(f, i, Vector2.INF, {}, boss): return
		elif s.id == "blademail" and hp_ratio < 0.80 and dist < 500.0:
			if Gear.use_item(f, i, Vector2.INF, {}, boss): return
		elif s.id == "mek" and hp_ratio < 0.68:
			if Gear.use_item(f, i, Vector2.INF, {}, boss): return
		elif s.id == "shiva" and dist <= 700.0:
			if Gear.use_item(f, i, Vector2.INF, {}, boss): return
		elif s.id in ["dagon", "dagon5", "orchid", "ethereal", "hex"] and dist <= 780.0:
			if Gear.use_item(f, i, h.pos, h, boss): return

	# 2. Try boss 6.83d spells (prefer ultimate at low HP or ready combat skills)
	if f.silenced(boss): return
	var side = f.opponent
	var order := [3, 0, 1, 2]
	for idx in order:
		if idx >= side.casts.size(): continue
		var sk: Dictionary = side.casts[idx]
		if sk.passive or sk.rank <= 0: continue
		if side.remaining(sk.id) > f.EPS or boss.mp < sk.cost: continue
		if float(sk.reach) > 0.0 and dist > float(sk.reach) + 180.0: continue
		var pt: Vector2 = h.pos if sk.target == "ground" else Vector2.INF
		if f.cast_target(idx, pt):
			return
