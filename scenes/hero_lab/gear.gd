extends RefCounted

## 6.83d item runtime for HeroLab & Roguelike.
## Every unit may carry up to 6 items in u.items (Array of Dictionaries).
const Data := preload("res://scenes/hero_lab/gear_data.gd")
const Book := preload("res://scenes/hero_lab/book.gd")
const Core := preload("res://combat/core.gd")
const ICE := Color("73dbff")
const GOLD := Color("ffd671")
const NATURE := Color("89d889")
const DARK := Color("cd96ff")
const BLOOD := Color("ff726a")
const MAX_SLOTS := 6


static func make_slot(id: String) -> Dictionary:
	var d := {"id": id, "cd_until": 0.0, "charges": 0, "uses": 0, "mode": 0}
	if id == "wand": d.charges = 10
	return d


static func has_item(u: Dictionary, id: String) -> bool:
	for s in u.get("items", []):
		if s.id == id: return true
	return false


static func find_slot(u: Dictionary, id: String) -> int:
	var items: Array = u.get("items", [])
	for i in items.size():
		if items[i].id == id: return i
	return -1


static func item_ids(u: Dictionary) -> Array:
	var out := []
	for s in u.get("items", []): out.append(s.id)
	return out


static func recalc(f, u: Dictionary, keep_ratio := true) -> void:
	if u.is_empty() or not u.get("player", false): return
	var old_max_hp: float = maxf(1.0, float(u.max_hp))
	var old_max_mp: float = maxf(1.0, float(u.max_mp))
	var hp_ratio: float = clampf(float(u.hp) / old_max_hp, 0.0, 1.0)
	var mp_ratio: float = clampf(float(u.mp) / old_max_mp, 0.0, 1.0)
	var is_hero: bool = (u == f.hero)
	var ranks: Array = f.ranks if is_hero else Book.ranks(u.code, u.level)
	var bonus: int = f.bonus if is_hero else 0
	var scepter_on: bool = (f.scepter if is_hero else false) or has_item(u, "scepter")
	var base: Dictionary = Book.stats(u.code, u.level, ranks, scepter_on, bonus)
	var entry: Dictionary = Book.HEROES[u.code]
	var extra_str := 0
	var extra_agi := 0
	var extra_int := 0
	var extra_hp := 0.0
	var extra_mp := 0.0
	var extra_hp_regen := 0.0
	var mana_pct := 0.0
	var extra_armor := 0.0
	var extra_dmg := 0.0
	var extra_ias := 0.0
	var boot_speed := 0.0
	var flat_speed := 0.0
	var resist_bonus := 0.0
	var evade_bonus := 0.0
	var block_val := 0.0
	var leech_val := 0.0
	var crit_chance := 0.0
	var crit_mult := 1.0
	var cleave_val := 0.0
	var scepter_counted := scepter_on
	for slot in u.get("items", []):
		if not Data.ITEMS.has(slot.id): continue
		if slot.id == "scepter" and scepter_counted:
			scepter_counted = false
			continue
		var m: Dictionary = Data.ITEMS[slot.id].mods
		extra_str += int(m.get("str", 0))
		extra_agi += int(m.get("agi", 0))
		extra_int += int(m.get("int", 0))
		if slot.id == "treads":
			if slot.mode == 0: extra_str += 8
			elif slot.mode == 1: extra_agi += 8
			else: extra_int += 8
		extra_hp += float(m.get("hp", 0.0))
		extra_mp += float(m.get("mp", 0.0))
		extra_hp_regen += float(m.get("hp_regen", 0.0))
		mana_pct += float(m.get("mana_pct", 0.0))
		extra_armor += float(m.get("armor", 0.0))
		extra_dmg += float(m.get("dmg", 0.0))
		extra_ias += float(m.get("ias", 0.0))
		if Data.ITEMS[slot.id].cat == "鞋类":
			boot_speed = maxf(boot_speed, float(m.get("speed", 0.0)))
		else:
			flat_speed += float(m.get("speed", 0.0))
		if m.has("resist"):
			resist_bonus = maxf(resist_bonus, float(m.resist))
		if m.has("evade"):
			evade_bonus = 1.0 - (1.0 - evade_bonus) * (1.0 - float(m.evade))
		block_val = maxf(block_val, float(m.get("block", 0.0)))
		leech_val = maxf(leech_val, float(m.get("leech", 0.0)))
		if float(m.get("crit_chance", 0.0)) > crit_chance:
			crit_chance = float(m.crit_chance)
			crit_mult = float(m.get("crit_mult", 2.0))
		cleave_val += float(m.get("cleave", 0.0))
	var primary_gain: int = extra_str if entry.attribute == "力量" else (extra_agi if entry.attribute == "敏捷" else extra_int)
	base.str += extra_str
	base.agi += extra_agi
	base.int += extra_int
	base.hp += 19 * extra_str + extra_hp
	base.mp += 13 * extra_int + extra_mp
	base.hp_regen += 0.03 * extra_str + extra_hp_regen
	base.mp_regen = (base.mp_regen + 0.04 * extra_int) * (1.0 + mana_pct)
	base.armor += 0.14 * extra_agi + extra_armor
	base.speed += boot_speed + flat_speed
	base.low += primary_gain
	base.high += primary_gain
	u.base = base
	u.max_hp = float(base.hp)
	u.max_mp = float(base.mp)
	u.armor = float(base.armor)
	if keep_ratio:
		u.hp = clampf(u.max_hp * hp_ratio, 1.0 if u.hp > 0 else 0.0, u.max_hp)
		u.mp = clampf(u.max_mp * mp_ratio, 0.0, u.max_mp)
	else:
		u.hp = u.max_hp
		u.mp = u.max_mp
	u.gear = {
		"dmg": extra_dmg, "ias": extra_ias, "resist": resist_bonus, "evade": evade_bonus,
		"block": block_val, "leech": leech_val, "crit_chance": crit_chance, "crit_mult": crit_mult,
		"cleave": cleave_val,
	}
	u.buffs.erase("装备加成")
	var mods := {}
	if extra_dmg != 0.0: mods.dmg = extra_dmg
	if extra_ias != 0.0: mods.ias = extra_ias
	if resist_bonus > 0.0: mods.resist = resist_bonus
	if evade_bonus > 0.0: mods.evade = evade_bonus
	if not mods.is_empty():
		f.buff(u, "装备加成", 99999.0, mods, 0)


static func equip(f, id: String, u: Dictionary = {}, keep_ratio := false) -> bool:
	if not Data.ITEMS.has(id): return false
	var target: Dictionary = f.hero if u.is_empty() else u
	if not target.has("items"): target.items = []
	if target.items.size() >= MAX_SLOTS: return false
	target.items.append(make_slot(id))
	if target == f.hero and id == "scepter":
		f.scepter = true
		f.refresh_commands()
	recalc(f, target, keep_ratio)
	return true


static func unequip(f, slot_idx: int, u: Dictionary = {}, keep_ratio := false) -> bool:
	var target: Dictionary = f.hero if u.is_empty() else u
	var items: Array = target.get("items", [])
	if slot_idx < 0 or slot_idx >= items.size(): return false
	var removed: Dictionary = items[slot_idx]
	items.remove_at(slot_idx)
	if target == f.hero and removed.id == "scepter" and not has_item(target, "scepter"):
		f.scepter = false
		f.refresh_commands()
	recalc(f, target, keep_ratio)
	return true


static func remaining(f, slot: Dictionary) -> float:
	return maxf(0.0, float(slot.get("cd_until", 0.0)) - f.clock)


static func use_item(f, slot_idx: int, point := Vector2.INF, selected := {}, actor := {}) -> bool:
	var u: Dictionary = f.hero if actor.is_empty() else actor
	if f.paused: return f.fail("训练已暂停")
	if not f.alive(u): return f.fail("英雄已倒下")
	if f.disabled(u) or f.has(u, "末日"): return f.fail("当前无法使用物品")
	var items: Array = u.get("items", [])
	if slot_idx < 0 or slot_idx >= items.size(): return f.fail("该装备栏为空")
	var slot: Dictionary = items[slot_idx]
	var def: Dictionary = Data.ITEMS[slot.id]
	if not def.has("active"): return f.fail(def.name + " · 被动装备")
	var act: Dictionary = def.active
	var left := remaining(f, slot)
	if left > f.EPS: return f.fail("%s 还需 %.1f 秒" % [def.name, left])
	var cost := float(act.cost)
	if not Core.can_pay(u, cost): return f.fail("魔法不足，还需 %d" % ceili(cost - u.mp))
	var automatic := not point.is_finite()
	var foe_team: int = 1 - int(u.team)
	var target: Dictionary = f.dummy if automatic and u == f.hero and f.alive(f.dummy) else f.nearest(point if not automatic else u.pos, foe_team)
	var aim_pt: Vector2 = target.pos if automatic and not target.is_empty() else (point if not automatic else u.pos + u.dir * 450.0)
	if act.target == "ally":
		target = u if automatic else f.nearest(point, u.team)
		if alive_selected(f, selected, u.team): target = selected
	elif act.target == "any":
		if alive_selected(f, selected, -1): target = selected
		elif not automatic:
			var friend: Dictionary = f.nearest(point, u.team, 110.0)
			if f.alive(friend) and (target.is_empty() or point.distance_to(friend.pos) < point.distance_to(target.pos)):
				target = friend
		elif slot.id in ["force"]:
			target = u
	elif act.target == "unit":
		if alive_selected(f, selected, foe_team): target = selected
	if act.target in ["unit", "ally", "any"]:
		if target.is_empty() or not f.alive(target): return f.fail("需要存活的目标")
		if float(act.reach) > 0.0 and u.pos.distance_to(target.pos) > float(act.reach) + f.EPS:
			return f.fail("%s 超出施法距离 (%d)" % [def.name, int(act.reach)])
	if act.target in ["unit", "any"] and target.team != u.team and f.has(target, "魔免"):
		return f.fail("目标魔免")

	var cd := float(act.cd)
	if slot.id == "bkb":
		cd = maxf(55.0, 80.0 - 5.0 * float(slot.uses))
	if slot.id == "wand" and int(slot.charges) <= 0:
		return f.fail("魔杖暂无充能")

	Core.spend(u, cost)
	slot.cd_until = float(f.clock) + cd
	if u == f.hero and f.state.has("trial") and not f.state.trial.play:
		f.state.trial.orders.append(-slot_idx - 1)
	f.cue("cast")
	f.note("%s   %s" % [def.name, "耗蓝 %d" % int(cost) if cost > 0 else "已触发"], GOLD)

	# Linken's Sphere check for enemy single-target active items
	if act.target in ["unit", "any"] and target.team != u.team and block_linken(f, target, def.name):
		return true

	match slot.id:
		"treads":
			slot.mode = (int(slot.mode) + 1) % 3
			recalc(f, u, true)
			f.note("动力鞋切换 · " + ["力量", "敏捷", "智力"][slot.mode], GOLD)
		"phase":
			f.buff(u, "相位移动", 4.0, {"move": 0.16, "pathing": 1.0})
		"arcane":
			f.fx("ring", u.pos, u.pos, 600, ICE, 0.45)
			for ally in f.around(u.pos, 600, u.team):
				f.heal(ally, 135.0, true)
		"wand":
			var amt: float = 15.0 * int(slot.charges)
			slot.charges = 0
			f.heal(u, amt, false)
			f.heal(u, amt, true)
		"blink":
			var diff: Vector2 = aim_pt - u.pos
			var dist := diff.length()
			if dist > 1200.0: diff = diff.normalized() * 960.0
			f.fx("cast", u.pos, u.pos, 60, ICE, 0.25)
			u.pos += diff
			if diff.length() > f.EPS: u.dir = diff.normalized()
			f.fx("ring", u.pos, u.pos, 80, ICE, 0.3)
		"bkb":
			var dur: float = maxf(5.0, 10.0 - float(slot.uses))
			slot.uses = int(slot.uses) + 1
			f.purge(u, false, true)
			f.buff(u, "魔免", dur, {}, 0)
			f.fx("ring", u.pos, u.pos, 95, GOLD, 0.45)
		"eul":
			var is_enemy: bool = (target.team != u.team)
			f.purge(target, false, not is_enemy)
			f.disable(target, 2.5, "吹起")
			f.fx("ring", target.pos, target.pos, 80, ICE, 2.5)
			if is_enemy:
				f.after(2.5, func(g):
					if g.alive(target): g.hit(target, 50.0, "吹风落地", 0, u)
				)
		"hex":
			f.disable(target, 3.5, "变羊")
			f.buff(target, "妖术减速", 3.5, {"speed": -999.0})
			f.fx("ring", target.pos, target.pos, 70, DARK, 0.45)
		"force":
			var push_dir: Vector2 = target.dir.normalized() if target.dir.length() > f.EPS else Vector2.RIGHT
			var dest: Vector2 = target.pos + push_dir * 600.0
			var start_p: Vector2 = target.pos
			f.fx("wave", start_p, dest, 45, ICE, 0.4)
			for step in range(1, 13):
				var ratio := float(step) / 12.0
				f.after(0.4 * ratio, func(g):
					if g.alive(target): target.pos = start_p.lerp(dest, ratio)
				)
		"dagon", "dagon5":
			var dmg := 800.0 if slot.id == "dagon5" else 400.0
			f.fx("bolt", u.pos, target.pos, 40, BLOOD, 0.35)
			f.hit(target, dmg, def.name, 0, u)
		"ethereal":
			var primary_val: float = float(u.base[u.attribute])
			var dmg: float = 75.0 + 2.0 * primary_val
			var travel: float = Vector2(u.pos).distance_to(Vector2(target.pos)) / 1200.0
			f.fx("shot", u.pos, target.pos, 32, NATURE, maxf(0.12, travel))
			f.after(travel, func(g):
				if not g.alive(target): return
				var dur: float = 3.0 if target.team != u.team else 4.0
				g.buff(target, "虚无", dur, {"move": -0.80 if target.team != u.team else 0.0, "magic_amp": 0.40})
				if target.team != u.team:
					g.hit(target, dmg, "虚灵冲击", 0, u)
			)
		"diffusal":
			var is_enemy: bool = (target.team != u.team)
			f.purge(target, false, not is_enemy)
			if is_enemy:
				f.buff(target, "净化减速", 4.0, {"move": -0.80})
			f.fx("ring", target.pos, target.pos, 75, DARK, 0.4)
		"orchid":
			f.buff(target, "灵魂燃烧", 5.0)
			f.buff(target, "沉默", 5.0)
			target._orchid_dmg = 0.0
			target._orchid_token = float(f.clock)
			var tok: float = float(f.clock)
			f.fx("ring", target.pos, target.pos, 75, BLOOD, 0.4)
			f.after(5.0, func(g):
				if g.alive(target) and float(target.get("_orchid_token", -1.0)) == tok:
					var burst: float = float(target.get("_orchid_dmg", 0.0)) * 0.30
					target.erase("_orchid_dmg")
					if burst > 0.0:
						g.fx("ring", target.pos, target.pos, 90, BLOOD, 0.4)
						g.hit(target, burst, "灵魂燃烧", 0, u)
			)
		"mek":
			f.fx("ring", u.pos, u.pos, 750, NATURE, 0.5)
			for ally in f.around(u.pos, 750, u.team):
				f.heal(ally, 250.0, false)
				f.buff(ally, "梅肯斯姆", 25.0, {"armor": 2.0})
		"pipe":
			f.fx("ring", u.pos, u.pos, 900, NATURE, 0.5)
			for ally in f.around(u.pos, 900, u.team):
				ally._pipe_shield = 400.0
				f.buff(ally, "魔法护盾", 12.0)
		"blademail":
			f.buff(u, "刃甲反伤", 4.5, {}, 0)
			f.fx("ring", u.pos, u.pos, 90, BLOOD, 0.4)
		"shiva":
			f.fx("ring", u.pos, u.pos, 900, ICE, 0.7)
			for foe in f.around(u.pos, 900, foe_team):
				if not f.has(foe, "魔免"):
					f.hit(foe, 200.0, "极寒冲击", 0, u)
					f.buff(foe, "极寒减速", 4.0, {"move": -0.40})
		"mjollnir":
			f.buff(target, "静电护盾", 15.0)
			f.fx("ring", target.pos, target.pos, 95, ICE, 0.4)
		"satanic":
			f.buff(u, "邪恶狂热", 3.5, {"leech": 1.75})
			f.fx("ring", u.pos, u.pos, 95, BLOOD, 0.4)
		"refresher":
			f.cooldowns.clear()
			if f.copied: f.copied.cooldowns.clear()
			for other in items:
				if other.id != "refresher":
					other.cd_until = 0.0
			f.fx("ring", u.pos, u.pos, 120, GOLD, 0.55)
			f.note("刷新球 · 技能与装备冷却已重置", GOLD)
	return true


static func alive_selected(f, selected: Dictionary, team: int) -> bool:
	if selected.is_empty() or not f.alive(selected) or selected not in f.units: return false
	return team == -1 or selected.team == team


static func block_linken(f, target: Dictionary, label: String) -> bool:
	var idx := find_slot(target, "linken")
	if idx < 0: return false
	var slot: Dictionary = target.items[idx]
	if remaining(f, slot) > f.EPS: return false
	slot.cd_until = f.clock + 17.0
	f.fx("ring", target.pos, target.pos, 90, ICE, 0.45)
	f.floating(target, "林肯抵挡", ICE)
	f.note("%s 被林肯法球抵挡" % label, ICE)
	return true


static func on_attack(f, source: Dictionary, v: Dictionary, amount: float) -> float:
	var g: Dictionary = source.get("gear", {})
	if g.is_empty(): return amount
	var out := amount
	if has_item(source, "deso"):
		f.buff(v, "腐蚀减甲", 15.0, {"armor": -7.0})
	if float(g.get("crit_chance", 0.0)) > 0.0 and f.random.randf() < float(g.crit_chance):
		out *= float(g.crit_mult)
		f.floating(v, "暴击!", BLOOD)
	return out


static func on_landed(f, source: Dictionary, v: Dictionary, dealt: float) -> void:
	if not f.alive(source): return
	var g: Dictionary = source.get("gear", {})
	var leech: float = float(g.get("leech", 0.0)) + f.stat(source, "leech")
	if leech > 0.0:
		f.heal(source, dealt * leech, false)
	if has_item(source, "diffusal") and f.alive(v) and not f.has(v, "魔免"):
		var burn := minf(float(v.mp), 25.0)
		v.mp -= burn
		if burn > 0.0:
			f.hit(v, burn, "法力损毁", 1, source)
	var cleave: float = float(g.get("cleave", 0.0))
	if cleave > 0.0 and float(source.base.reach) <= 200.0:
		for other in f.around(v.pos, 250.0, 1 - source.team):
			if other != v:
				f.hit(other, dealt * cleave, "分裂", 2, source)
	var has_mj := has_item(source, "mjollnir")
	var has_ml := has_item(source, "maelstrom")
	if (has_mj or has_ml) and f.random.randf() < 0.25:
		var bounces := 8 if has_mj else 4
		var bolt_dmg := 150.0 if has_mj else 120.0
		var seen := [v]
		var cur := v
		f.fx("bolt", source.pos, cur.pos, 24, ICE, 0.25)
		f.hit(cur, bolt_dmg, "连锁闪电", 0, source)
		for _b in range(1, bounces):
			var nxt: Dictionary = f.nearest(cur.pos, 1 - source.team, 650.0, seen)
			if nxt.is_empty(): break
			seen.append(nxt)
			f.fx("bolt", cur.pos, nxt.pos, 24, ICE, 0.22)
			f.hit(nxt, bolt_dmg, "连锁闪电", 0, source)
			cur = nxt


static func on_incoming(f, v: Dictionary, value: float, source: Dictionary, kind: int) -> float:
	var out := value
	if kind == 1:
		var blk: float = float(v.get("gear", {}).get("block", 0.0))
		if blk > 0.0 and f.random.randf() < 0.80:
			var amount: float = blk if float(v.base.reach) <= 200.0 else blk * 0.5
			out = maxf(0.0, out - amount)
	if kind == 0 and f.has(v, "魔法护盾"):
		var shield: float = float(v.get("_pipe_shield", 0.0))
		if shield > 0.0:
			var absorbed: float = minf(shield, out)
			v._pipe_shield = shield - absorbed
			out -= absorbed
			if float(v._pipe_shield) <= f.EPS: v.buffs.erase("魔法护盾")
	return out


static func on_hit(f, v: Dictionary, actual: float, source: Dictionary, kind: int, label: String) -> void:
	if actual <= 0.0: return
	if source.get("player", false) and source.team != v.team:
		v._last_hero_hurt = f.clock
		var blink_i := find_slot(v, "blink")
		if blink_i >= 0:
			var s: Dictionary = v.items[blink_i]
			s.cd_until = maxf(float(s.cd_until), f.clock + 3.0)
	if f.has(v, "灵魂燃烧") and label != "灵魂燃烧":
		v._orchid_dmg = float(v.get("_orchid_dmg", 0.0)) + actual
	if f.has(v, "刃甲反伤") and label != "刃甲反弹" and f.alive(source) and source != v:
		f.hit(source, actual, "刃甲反弹", kind, v)
	if f.has(v, "静电护盾") and label != "静电反击" and f.alive(source) and source.team != v.team and f.random.randf() < 0.20:
		f.fx("bolt", v.pos, source.pos, 24, ICE, 0.22)
		f.hit(source, 200.0, "静电反击", 0, v)


static func on_pulse(f) -> void:
	for u in f.units:
		if not f.alive(u): continue
		if has_item(u, "shiva"):
			for foe in f.around(u.pos, 900.0, 1 - u.team):
				f.buff(foe, "希瓦光环", 0.25, {"ias": -40.0})
		if has_item(u, "heart"):
			var wait := 4.0 if float(u.base.reach) <= 200.0 else 6.0
			if f.clock - float(u.get("_last_hero_hurt", -99.0)) >= wait:
				f.heal(u, u.max_hp * 0.02 * 0.1, false)


static func on_enemy_spell(f, caster: Dictionary) -> void:
	for u in f.units:
		if not f.alive(u) or u.team == caster.team: continue
		if u.pos.distance_to(caster.pos) > 1200.0: continue
		var idx := find_slot(u, "wand")
		if idx >= 0:
			var s: Dictionary = u.items[idx]
			s.charges = mini(17, int(s.charges) + 1)
