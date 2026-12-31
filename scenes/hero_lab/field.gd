extends RefCounted

## Distances are Warcraft map units. A cast spends mana and starts its cooldown
## on release. The scene only draws the events emitted by this fixed-step clock.
const Book := preload("res://scenes/hero_lab/book.gd")
const Core := preload("res://combat/core.gd")
const Enemies := preload("res://scenes/hero_lab/enemies.gd")
const Gear := preload("res://scenes/hero_lab/gear.gd")
const Kits := preload("res://scenes/hero_lab/kits.gd")
const Secondary := preload("res://scenes/hero_lab/secondary.gd")
const TICK := 1.0 / 60.0
const EPS := 0.000001
const TYPES := ["魔法", "物理", "纯粹", "移除"]
const NORMAL := Color("e8b870")
const SPELL := Color("71d6e5")
const PURE := Color("ff9279")
const HEAL := Color("72e5aa")
const PRISM := Color("c7a0ff")

var code: String
var level: int
var manual: bool
var ranks: Array
var bonus := 0
var scepter := false
var distance := 450
var pack := false
var immune := false
var counter := false
var night := false
var paused := false
var encounter_mode := false
var target_code := "H000"
var hero: Dictionary
var dummy: Dictionary
var units := []
var state := {}
var casts := []
var cooldowns := {}
var action := {}
var events := []
var history := []
var visuals := []
var sounds := []
var clock := 0.0
var ticks := 0
var total := 0.0
var hits := 0
var last_hit := 0.0
var received := 0.0
var message := ""
var move_to := Vector2.ZERO
var walking := false
var generation := 0
var unit_serial := 0
var random := RandomNumberGenerator.new()
var core := Core.new()
var hero_items: Array = []
var behavior
var opponent
var copied
var owner_field: WeakRef
var reversed := false


func _init(id := "Nfir", start_level := 16, choose := false) -> void:
	select(id, start_level, choose)


func select(id: String, start_level: int, choose: bool) -> void:
	if not Book.HEROES.has(id): return
	code = id
	level = clampi(start_level, 1, 25)
	manual = choose
	ranks = Book.ranks(code, level, manual)
	bonus = 0
	reset()


func free_points() -> int:
	return level - bonus - ranks[0] - ranks[1] - ranks[2] - ranks[3]


func learn(i: int) -> bool:
	if i < 0 or i > 4 or free_points() <= 0: return false
	if i == 4:
		if bonus >= 10 or code == "H00U" or level < 1+2*bonus: return false
		bonus += 1
	else:
		var required := Book.need(Book.HEROES[code].skills[i], ranks[i])
		if required == 0 or level < required: return false
		ranks[i] += 1
	reset()
	return true


func next_unit_id() -> int:
	if owner_field: return owner_field.get_ref().next_unit_id()
	unit_serial += 1
	return unit_serial


func unit(id: String, lv: int, build: Array, team: int, pos: Vector2, staff := false, plus := 0) -> Dictionary:
	var base := Book.stats(id, lv, build, staff, plus)
	var u := {"uid":next_unit_id(),"code":id, "name":Book.HEROES[id].name, "team":team, "pos":pos, "level":lv, "base":base,
		"attribute":{"力量":"str","敏捷":"agi","智力":"int"}[Book.HEROES[id].attribute],
		"hp":float(base.hp), "max_hp":float(base.hp), "mp":float(base.mp), "max_mp":float(base.mp),
		"armor":float(base.armor), "resist":0.25, "buffs":{}, "ready":0.0, "player":true,
		"items":[], "gear":{},
		"dir":Vector2.RIGHT if team == 0 else Vector2.LEFT, "until":0.0, "kind":"英雄"}
	units.append(u)
	return u


func reset(gap := -1) -> void:
	if gap > 0: distance = gap
	ticks = 0
	clock = 0.0
	generation += 1
	opponent = null
	copied = null
	events.clear()
	units.clear()
	casts.clear()
	history.clear()
	visuals.clear()
	sounds.clear()
	state = {}
	action = {}
	cooldowns = {}
	hits = 0
	last_hit = 0.0
	total = 0.0
	received = 0.0
	paused = false
	encounter_mode = false
	walking = false
	message = ""
	random.seed = 683
	hero = unit(code, level, ranks, 0, Vector2.ZERO, scepter, bonus)
	dummy = unit(target_code, 10, Book.ranks(target_code, 10), 1, Vector2(distance, 0))
	dummy.ready = 1.0
	if immune: buff(dummy, "魔免", 99999.0)
	if pack:
		for i in [-1, 1]:
			var add := summon("近战兵", 1, dummy.pos + Vector2(105, 135 * i), 550, 21, 99999, 128)
			add.armor = 2.0
			add.resist = 0.0
		var friend := unit("H001", 6, Book.ranks("H001", 6), 0, Vector2(-140, 145))
		friend.hp *= 0.5
	Kits.start(self)
	for item_id in hero_items:
		Gear.equip(self, item_id, hero, false)
	refresh_commands()


# Every spell set uses the same terrain, including an opponent's borrowed
# spells. Each keeps its own buffs, eyes and web placement.
func spell_sets() -> Array:
	if owner_field: return owner_field.get_ref().spell_sets()
	var sides := [self]
	if copied: sides.append(copied)
	if opponent:
		sides.append(opponent)
		if opponent.copied: sides.append(opponent.copied)
	return sides


func prepare_opponent():
	if not opponent:
		opponent = Secondary.create(self,true)
		if state.has("pending_spells"):
			opponent.state.merge(state.pending_spells)
			state.erase("pending_spells")
	return opponent


func activate_target() -> bool:
	if paused or not alive(dummy): return fail("请继续或重置训练")
	if not opponent:
		state.erase("trial")
		prepare_opponent()
		note("靶子 · 已启用"+dummy.name+"的英雄能力",PRISM)
	return true


func cast_target(index:int,point:=Vector2.INF) -> bool:
	if paused or not alive(dummy): return fail("请继续或重置训练")
	var side = prepare_opponent()
	if index < 0 or index >= side.casts.size(): return fail("靶子没有这个技能")
	if side.casts[index].target != "ground": point = Vector2.INF
	return Secondary.issue(self,side,index,point)


func refresh_commands() -> void:
	casts = []
	for i in 4:
		var s: Dictionary = Book.HEROES[code].skills[i]
		var n: int = ranks[i]
		var j := maxi(0, n - 1)
		var d := {"id":s.id, "label":s.name, "key":s.key, "slot":i, "rank":n,
			"cost":float(s.mp[j]), "cd":float(s.cd[j]), "reach":float(s.reach[j]),
			"point":float(hero.base.cast), "passive":s.key == "", "tip":"", "target":"unit"}
		casts.append(d)
	Kits.commands(self)
	if owner_field and not reversed:
		var parent = owner_field.get_ref()
		if parent and parent.copied==self: parent.refresh_commands()


func extra(id: String, label: String, key: String, rank: int, cost: float, cd: float, reach := 0.0, point := 0.0) -> void:
	casts.append({"id":id, "label":label, "key":key, "rank":rank, "slot":-1, "cost":cost,
		"cd":cd, "reach":reach, "point":point, "passive":false, "tip":"", "target":"unit"})


func rank(id: String) -> int:
	for i in 4:
		if Book.HEROES[code].skills[i].id == id: return ranks[i]
	return 0


func alive(u: Dictionary) -> bool:
	return not u.is_empty() and u.hp > 0 and (u.until <= 0 or u.until > clock)


func summon(label: String, team: int, pos: Vector2, hp: float, damage: float, duration: float, reach := 128.0, period := 1.5) -> Dictionary:
	var u := unit("H000", 1, [0,0,0,0], team, pos)
	u.name = label
	u.kind = "单位"
	u.player = false
	u.max_hp = hp
	u.hp = hp
	u.base.low = damage
	u.base.high = damage
	u.base.reach = reach
	u.base.bat = period
	u.base.agi = 0
	u.base.speed = 320
	u.armor = 0.0
	u.resist = 0.0
	u.ready = clock + 0.35
	u.until = clock + duration
	return u


func around(at: Vector2, radius: float, team := 1) -> Array:
	var targets := []
	for u in units:
		if alive(u) and (team == -1 or u.team == team) and at.distance_squared_to(u.pos) <= radius * radius + EPS:
			targets.append(u)
	return targets


func enemies_of(u: Dictionary, radius: float) -> Array:
	return around(u.pos,radius,1-u.team)


func nearest(at: Vector2, team := 1, radius := 99999.0, exclude := []) -> Dictionary:
	var best := {}
	var limit := radius
	for u in units:
		if u.team != team or not alive(u) or u in exclude: continue
		var d := at.distance_to(u.pos)
		if d <= limit:
			limit = d
			best = u
	return best


func ally() -> Dictionary:
	for u in units:
		if u.team == 0 and u != hero and u.player and alive(u): return u
	return hero


func gap() -> float:
	return hero.pos.distance_to(dummy.pos)


func note(line: String, color := NORMAL) -> void:
	message = line
	if owner_field:
		var parent = owner_field.get_ref()
		if parent: parent.note(line,color)
		return
	history.push_front({"when":clock, "text":line, "tint":color})
	if history.size() > 60: history.pop_back()


func cue(kind: String) -> void:
	if owner_field:
		var parent = owner_field.get_ref()
		if parent: parent.cue(kind)
		return
	if sounds.size() < 8 and kind not in sounds:
		sounds.append(kind)


func fx(kind: String, a: Vector2, b: Vector2, radius := 0.0, tint := SPELL, duration := 0.4, label := "") -> void:
	visuals.append({"kind":kind, "a":a, "b":b, "radius":radius, "tint":tint, "start":clock,
		"duration":maxf(duration, TICK), "label":label})
	if visuals.size() > 140: visuals.pop_front()


func floating(u: Dictionary, text: String, tint: Color) -> void:
	var at: Vector2 = u.pos
	var slot: int = int(u.get("_float_slot", 0))
	u._float_slot = (slot + 1) % 3
	var side := -1 if u.team == 0 else 1
	visuals.append({"kind":"text", "a":at, "b":at, "radius":float(slot), "tint":tint, "start":clock,
		"duration":0.95, "label":text, "side":side})
	if visuals.size() > 140: visuals.pop_front()


func after(delay: float, perform: Callable) -> void:
	if delay <= EPS:
		perform.call(self)
	else:
		events.append({"at":clock + delay, "do":perform})


func every(count: int, interval: float, perform: Callable, first := -1.0) -> void:
	for i in count:
		after((interval if first < 0.0 else first) + interval * i, perform)


const UNDISPELLABLE := ["魔免","无敌","末日","决斗","冰晶爆轰","石化","支配死灵","炽魂",
	"法术护盾","腐蚀外表","腐肉堆积","崎岖外表","长大！","幻象","幽冥守卫","自然秩序","削弱魔抗","失效力场"]
const STRONG_DISPEL := ["眩晕","睡眠","冻结","变羊"]


func buff(u: Dictionary, tag: String, duration: float, mods := {}, dispel := -1) -> void:
	if not alive(u): return
	var level := dispel
	if level < 0:
		if tag in UNDISPELLABLE or duration > 9000.0: level = 0
		elif tag in STRONG_DISPEL: level = 2
		else: level = 1
	u.buffs[tag] = {"until":clock + duration, "duration":duration, "mods":mods, "dispel":level}


func _is_negative_buff(tag: String, entry: Dictionary) -> bool:
	if tag in ["眩晕","变羊","吹起","睡眠","冻结","禁锢","沉默","缴械","缠绕","发芽","嘲讽","倒戈","束缚","虚无","减速","磁化","静默诅咒","遗言","魂之挽歌"]:
		return true
	var mods: Dictionary = entry.get("mods", {})
	for key in ["move","ias","armor","dmg","attack","resist","mana"]:
		if float(mods.get(key, 0.0)) < 0.0: return true
	if float(mods.get("taken", 0.0)) > 0.0 or float(mods.get("magic_amp", 0.0)) > 0.0 or float(mods.get("miss", 0.0)) > 0.0:
		return true
	return false


func purge(u: Dictionary, strong := false, negative_only := true) -> int:
	if not alive(u): return 0
	var cap := 2 if strong else 1
	var removed := 0
	for tag in u.buffs.keys():
		var entry: Dictionary = u.buffs[tag]
		if entry.until <= clock + EPS: continue
		var lvl: int = int(entry.get("dispel", 1))
		if lvl <= 0 or lvl > cap: continue
		if negative_only and not _is_negative_buff(tag, entry): continue
		if not negative_only and _is_negative_buff(tag, entry): continue
		u.buffs.erase(tag)
		removed += 1
	return removed


func has(u: Dictionary, tag: String) -> bool:
	return not u.is_empty() and u.buffs.has(tag) and u.buffs[tag].until > clock + EPS


func stat(u: Dictionary, tag: String) -> float:
	var value := 0.0
	for key in u.buffs:
		var entry: Dictionary = u.buffs[key]
		if entry.until > clock + EPS: value += entry.mods.get(tag, 0)
	return value


func disable(v: Dictionary, duration: float, tag := "眩晕", pierce := false) -> void:
	if duration <= 0 or not alive(v) or (has(v, "魔免") and not pierce) or has(v, "无敌"): return
	buff(v, tag, duration)
	cue("stun")
	if v == hero and tag in ["眩晕", "变羊", "吹起", "睡眠"]: stop()


func silenced(u: Dictionary) -> bool:
	return has(u,"沉默") or has(u,"末日")


func disabled(u: Dictionary) -> bool:
	for tag in ["眩晕", "变羊", "吹起", "睡眠", "冻结", "禁锢"]:
		if has(u, tag): return true
	return false


func heal(u: Dictionary, amount: float, mana := false) -> void:
	if not alive(u) or amount <= 0: return
	if not mana and has(u,"冰晶爆轰"): return
	if not mana and u.has("delayed_life"):
		u.delayed_life.heal += amount
		return
	var before: float = u.mp if mana else u.hp
	Core.restore(u, amount, mana)
	var restored: float = (u.mp if mana else u.hp) - before
	if restored >= 1.0:
		floating(u, "+%d" % roundi(restored), SPELL if mana else HEAL)
		cue("heal")


func armor(u: Dictionary) -> float:
	return u.armor + stat(u, "armor") + Kits.armor(self, u)


func resistance(u: Dictionary) -> float:
	var base_r: float = u.resist * maxf(0.0, 1.0 - clampf(stat(u, "base_resist_cut"), 0.0, 1.0))
	var mult := 1.0 - base_r
	for key in u.buffs:
		var entry: Dictionary = u.buffs[key]
		if entry.until <= clock + EPS: continue
		if entry.mods.has("resist"):
			mult *= (1.0 - float(entry.mods.resist))
	return clampf(1.0 - mult, -2.0, 1.0)


func hit(v: Dictionary, amount: float, label: String, kind := 0, attacker := {}) -> float:
	if amount <= 0 or not alive(v): return 0.0
	if owner_field:
		var field = owner_field.get_ref()
		if not field: return 0.0
		Secondary.flip(self)
		var dealt: float = field.hit(v,amount,label,kind,hero if attacker.is_empty() else attacker)
		Secondary.flip(self)
		return dealt
	if has(v, "无敌") or has(v, "吹起") or has(v, "禁锢"): return 0.0
	if (kind == 0 and has(v, "魔免")) or (kind == 1 and has(v, "虚无")):
		note(label + " · 已免疫", PRISM)
		return 0.0
	var source: Dictionary = hero if attacker.is_empty() else attacker
	var value := amount
	if kind == 0:
		var reduction := resistance(v)
		value *= (1.0 - reduction) * maxf(0, 1.0 + stat(v, "magic_amp"))
	elif kind == 1:
		value *= Core.armor_multiplier(armor(v))
	if kind != 3:
		value *= maxf(0, 1.0 + stat(v, "taken"))
		value = Gear.on_incoming(self, v, value, source, kind)
		value = Kits.before_hit(self, v, value, source, kind)
		if opponent: value = Secondary.incoming(self,v,value,source,kind)
	if value <= 0.0: return 0.0
	if v.has("delayed_life"):
		v.delayed_life.damage += value
		floating(v,"延后 %.0f" % value,PRISM)
		return 0.0
	var actual := core.damage(v, value)
	var tint: Color = [SPELL, NORMAL, PURE, PRISM][kind]
	floating(v, "−%.1f" % actual, tint)
	cue("heavy" if actual >= 220.0 else "hit")
	if v == dummy:
		last_hit = actual
		total += actual
		hits += 1
		note("%s   %s  %.2f" % [label, TYPES[kind], actual], tint)
	elif v == hero:
		received += actual
		note("自身受伤 · %s   %s  %.2f" % [label,TYPES[kind],actual],PURE)
	Gear.on_hit(self, v, actual, source, kind, label)
	Kits.on_hit(self, v, actual, source, kind, label)
	if opponent: Secondary.on_hit(self,v,actual,source,kind,label)
	if not alive(v):
		note(v.name + " 倒下", PURE)
		Enemies.on_unit_death(self, v, source)
		Kits.death(self, v, source)
	return actual


func area(at: Vector2, radius: float, amount: float, label: String, kind := 0, stun := 0.0, tint := SPELL) -> void:
	fx("ring", at, at, radius, tint)
	for v in around(at, radius):
		hit(v, amount, label, kind)
		disable(v, stun)


func blast(v: Dictionary, amount: float, label: String, kind := 0, stun := 0.0, speed := 0.0, tint := SPELL) -> void:
	if not alive(v): return
	var flight: float = hero.pos.distance_to(v.pos) / speed if speed > 0 else 0.0
	fx("bolt" if speed <= 0 else "shot", hero.pos, v.pos, 30, tint, flight if flight > 0 else 0.32)
	after(flight, func(g):
		g.hit(v, amount, label, kind)
		g.disable(v, stun)
	)


func line(o: Dictionary, length: float, width: float, amount: float, speed: float, label: String,
		kind := 0, stun := 0.0, tint := SPELL, end_width := 0.0) -> void:
	var end: Vector2 = o.origin + o.dir * length
	fx("wave", o.origin, end, width, tint, length / maxf(1.0, speed))
	for v in around(o.origin, length + width):
		var progress: float = clampf((v.pos - o.origin).dot(o.dir), 0.0, length)
		var radius := lerpf(width, end_width, progress / length) if end_width > 0 else width
		var center: Vector2 = o.origin + o.dir * progress
		after(progress / maxf(1.0, speed), func(g):
			if v.pos.distance_to(center) <= radius + EPS:
				g.hit(v, amount, label, kind)
				g.disable(v, stun)
		)


func remaining(id: String) -> float:
	if copied and copied.cooldowns.has(id): return copied.remaining(id)
	return maxf(0, cooldowns.get(id, 0.0) - clock)


func fail(reason: String) -> bool:
	message = reason
	return false


func cast(i: int, point := Vector2.INF, selected := {}) -> bool:
	if i < 0 or i >= casts.size(): return false
	if paused: return fail("训练已暂停")
	if not alive(hero): return fail("英雄已倒下，请重置")
	if (disabled(hero) or silenced(hero)) and not casts[i].get("free_cast",false): return fail("当前被控制")
	var s: Dictionary = casts[i].duplicate()
	if owner_field and not reversed: s.point = minf(0.1,s.point)
	if s.has("stolen") and copied:
		if not Secondary.issue(self,copied,s.stolen,point,selected): return false
		if not action.is_empty(): action = {}
		walking = false
		return true
	if s.rank == 0: return fail("请先学习 " + s.label)
	if s.passive: return fail(s.label + " · 被动技能")
	if s.has("mana_ratio"): s.cost = floori(hero.mp*s.mana_ratio)
	if remaining(s.id) > EPS: return fail("%s 还需 %.1f 秒" % [s.label, remaining(s.id)])
	if not Core.can_pay(hero, s.cost): return fail("魔法不足，还需 %d" % ceili(s.cost - hero.mp))
	var automatic := not point.is_finite()
	if automatic: point = dummy.pos
	var v := dummy if automatic and alive(dummy) else nearest(point)
	if s.target == "ally":
		v = ally() if automatic else nearest(point,0)
	elif s.target == "any" and not automatic:
		var friend := nearest(point,0,105)
		if alive(friend) and (not alive(v) or point.distance_to(friend.pos)<point.distance_to(v.pos)):
			v = friend
	var track: bool = s.target in ["unit","ally","any"]
	if track and alive(selected) and selected in units:
		if s.target=="any" or selected.team==int(s.target=="unit"): v = selected
	if v.is_empty():
		if track: return fail("需要存活的目标，请重置")
		v = dummy
	var aim: Vector2 = v.pos if track else point
	var o := {"skill":s, "name":s.label, "rank":s.rank, "id":s.id, "slot":s.slot, "victim":v,
		"point":aim, "reach":s.reach, "delay":s.point, "start":clock, "kind":"skill", "automatic":automatic}
	if not Kits.allow(self, o): return false
	return _queue(o)


func _queue(o: Dictionary) -> bool:
	if copied: copied.stop()
	if state.get("channel_until",0.0) > clock: stop()
	action = o
	walking = false
	if not _approach(0.0):
		message = "走入射程 · " + o.name
	return true


func _approach(dt: float) -> bool:
	var o := action
	if o.is_empty() or o.has("release"): return true
	if o.kind == "attack" or o.skill.target in ["unit","ally","any"]:
		if not alive(o.victim):
			stop()
			return false
		o.point = o.victim.pos
	var diff: Vector2 = o.point - hero.pos
	if o.reach > 0 and diff.length() > o.reach + EPS:
		if has(hero, "缠绕") or has(hero,"发芽"): return false
		if dt > 0: walk_step(hero,o.point,minf(diff.length() - o.reach, speed(hero) * dt))
		hero.dir = diff.normalized()
		return false
	if diff.length() > EPS and (o.kind == "attack" or o.skill.target not in ["self", "facing", "ally"]):
		hero.dir = diff.normalized()
	o.origin = hero.pos
	o.dir = hero.dir
	o.release = clock + o.delay
	o.at = clock
	message = o.name + " · 准备出手"
	if o.delay <= EPS: _release()
	return true


func stop() -> void:
	if not action.is_empty(): message = action.name + " · 已取消"
	action = {}
	walking = false
	state.channel_until = -1.0
	state.channel_number = state.get("channel_number", 0) + 1
	if copied: copied.stop()
	for hold in state.get("holds",[]):
		if is_same(hold.unit.buffs.get(hold.tag), hold.effect): hold.unit.buffs.erase(hold.tag)
	state.erase("holds")


func move(point: Vector2) -> void:
	if paused or not alive(hero) or has(hero,"决斗"): return
	stop()
	move_to = point
	walking = true


func _release() -> void:
	var o := action
	action = {}
	if o.kind == "attack":
		hero.ready = o.at + attack_period(hero)
		strike(hero, o.victim)
		return
	if o.skill.target in ["unit","ally","any"] and not alive(o.victim): return
	if o.skill.has("mana_ratio"): o.skill.cost = floori(hero.mp*o.skill.mana_ratio)
	if not Core.can_pay(hero, o.skill.cost) or not Kits.allow(self, o): return
	var before: float = hero.mp
	Core.spend(hero, o.skill.cost)
	cooldowns[o.id] = clock + o.skill.cd
	var event := {"time":clock, "name":o.name, "delay":clock - o.at, "before":before, "after":hero.mp, "cost":o.skill.cost}
	state.last = event
	if state.has("trial"):
		state.trial.spent += event.cost
		state.trial.delays.append(event.delay)
		state.trial.orders.append(Kits.RAZES.find(o.id) if o.id in Kits.RAZES else o.slot)
	Secondary.announce(self,o)
	Gear.on_enemy_spell(self, hero)
	note("%s   %.2f 秒   %d → %d 蓝" % [Secondary.prefix(self)+o.name, event.delay, roundi(before), roundi(hero.mp)])
	fx("cast", hero.pos, hero.pos, 55, PRISM, 0.28)
	cue("cast")
	if o.skill.target in ["unit", "any"] and o.victim.team != hero.team and Gear.block_linken(self, o.victim, o.name):
		refresh_commands()
		return
	Kits.cast(self, o)
	refresh_commands()


func equip_item(item_id: String) -> bool:
	if hero_items.size() >= Gear.MAX_SLOTS or not Gear.Data.ITEMS.has(item_id):
		return fail("装备栏已满（最多 6 格）")
	hero_items.append(item_id)
	if item_id == "scepter": scepter = true
	return Gear.equip(self, item_id, hero, true)


func unequip_item(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= hero_items.size(): return false
	var removed: String = hero_items[slot_idx]
	hero_items.remove_at(slot_idx)
	if removed == "scepter" and "scepter" not in hero_items: scepter = false
	return Gear.unequip(self, slot_idx, hero, true)


func use_item(slot_idx: int, point := Vector2.INF, selected := {}) -> bool:
	return Gear.use_item(self, slot_idx, point, selected, hero)


func is_night() -> bool:
	return night or has(hero,"夜幕降临")


func speed(u: Dictionary) -> float:
	if has(u,"变狼"): return 650.0
	var limit := 2000 if stat(u,"uncapped")>0 else 522
	return clampf((u.base.speed+stat(u,"speed"))*(1.0+stat(u,"move")),100,limit)


func walk_step(u: Dictionary, to: Vector2, distance_left: float) -> void:
	if stat(u,"pathing")>0.0:
		u.pos = u.pos.move_toward(to,distance_left)
		return
	if has(u,"发芽"): return
	var next: Vector2 = u.pos.move_toward(to,distance_left)
	if has(u,"束缚") and u.leash.distance_to(next)>275: return
	if state.has("fence") and state.fence.until>clock and u.team==1 and not has(u,"魔免"):
		var ring: Dictionary = state.fence
		if (u.pos.distance_to(ring.at)<ring.radius)!=(next.distance_to(ring.at)<ring.radius): return
	if state.has("wall") and state.wall.expires > clock:
		var ab: Vector2 = state.wall.b-state.wall.a
		var axis := ab.normalized()
		var t: float = clampf((next-state.wall.a).dot(axis),0,ab.length())
		var close: Vector2 = state.wall.a+axis*t
		if next.distance_to(close)<52 and u.pos.distance_to(close)>next.distance_to(close): return
	for obstacle in state.get("cogs",[]):
		if not alive(obstacle) or u==obstacle: continue
		var d := next.distance_to(obstacle.pos)
		if d < obstacle.barrier and d < u.pos.distance_to(obstacle.pos): return
	u.pos = next


func attack_period(u: Dictionary) -> float:
	return u.base.bat / clampf(1.0 + (u.base.agi + stat(u, "ias")) / 100.0, 0.2, 6.0)


func attack_damage(u: Dictionary, roll: float, bonus := 0.0) -> float:
	return (roll+stat(u,"dmg")+bonus) * maxf(0.0,1.0+stat(u,"attack"))


func attack(point := Vector2.INF, selected := {}) -> bool:
	var foe := nearest(point) if point.is_finite() else dummy
	if alive(selected) and selected in units and selected.team==1: foe = selected
	if not alive(hero) or not alive(foe): return fail("请先重置训练")
	if paused or disabled(hero) or has(hero, "缴械") or has(hero,"决斗"): return fail("当前不能攻击")
	if hero.ready > clock + EPS: return fail("还未到攻击间隔")
	var reach: float = hero.base.reach + stat(hero, "reach")
	return _queue({"kind":"attack", "victim":foe, "point":foe.pos, "name":"普通攻击",
		"reach":reach, "delay":hero.base.hit * attack_period(hero) / hero.base.bat})


func strike(source: Dictionary, v: Dictionary, extra_damage := 0.0, trigger := true) -> void:
	if not alive(source) or not alive(v) or has(source, "缴械"): return
	if opponent and (source==dummy or source.get("master",{})==dummy):
		Secondary.flip(opponent)
		opponent.strike(source,v,extra_damage,trigger)
		Secondary.flip(opponent)
		return
	var b: Dictionary = source.base
	var roll: float = random.randi_range(roundi(b.low), roundi(b.high))
	if source == hero:
		var data: Dictionary = Book.HEROES[code].stats
		roll = b.low - data.ua1d
		for die in data.ua1d:
			roll += random.randi_range(1, data.ua1s)
	var amount := attack_damage(source,roll,extra_damage)
	if trigger:
		amount = Gear.on_attack(self, source, v, amount)
		amount = Kits.attack(self, source, v, amount)
	var travel: float = source.pos.distance_to(v.pos) / Kits.projectile(self, source) if b.reach > 200.0 else 0.0
	fx("shot" if travel > 0 else "slash", source.pos, v.pos, 22, NORMAL, travel if travel > 0 else 0.25)
	after(travel, func(g):
		if not g.alive(v): return
		if g.random.randf() < maxf(g.stat(v, "evade"), g.stat(source, "miss")):
			g.floating(v, "闪避", PRISM)
			return
		var dealt: float = g.hit(v, amount, "普攻" if source == g.hero else source.name, 1, source)
		if trigger and dealt>0.0:
			Gear.on_landed(g, source, v, dealt)
			Kits.landed(g,source,v,dealt)
			if g.reversed:
				var field = g.owner_field.get_ref()
				if field:
					Secondary.flip(g)
					field.Kits.landed(field,source,v,dealt)
					Secondary.flip(g)
	)


func run_events() -> void:
	for e in events.duplicate():
		if e.at <= clock + EPS:
			events.erase(e)
			e.do.call(self)


func blocked_order() -> bool:
	if action.get("skill",{}).get("free_cast",false): return false
	var stunned := disabled(hero)
	var muted := silenced(hero)
	if not stunned and not muted: return false
	var cancel: bool = not action.is_empty() and (stunned or action.kind=="skill")
	if cancel or state.get("channel_until",0)>clock: stop()
	return stunned


func step_order() -> void:
	if not action.is_empty() and _approach(TICK) and not action.is_empty() and clock + EPS >= action.release:
		_release()


func advance(frames: int) -> void:
	for frame in frames:
		if paused: return
		ticks += 1
		clock = ticks * TICK
		Kits.tick(self)
		run_events()
		if opponent: Secondary.tick(self,opponent)
		if copied: Secondary.tick(self,copied)
		if encounter_mode: Enemies.step_ai(self)
		for u in units:
			if not alive(u): continue
			for key in u.buffs.keys():
				if u.buffs[key].until <= clock + EPS: u.buffs.erase(key)
			if u == hero:
				var regen: float = (hero.base.hp_regen + stat(hero,"regen"))*TICK
				if hero.has("delayed_life"): heal(hero,regen)
				else: Core.restore(hero,regen)
				Core.restore(hero, (hero.base.mp_regen + stat(hero, "mana")) * TICK, true)
				if blocked_order(): continue
				if walking and not has(hero, "缠绕"):
					hero.dir = hero.pos.direction_to(move_to)
					walk_step(hero,move_to,speed(hero)*TICK)
					if hero.pos.is_equal_approx(move_to): walking = false
				step_order()
				if encounter_mode and action.is_empty() and not walking and state.get("channel_until", 0.0) <= clock:
					if not has(hero, "缴械") and clock >= hero.ready:
						var auto_foe := dummy if alive(dummy) and dummy.team == 1 else nearest(hero.pos, 1)
						if alive(auto_foe) and hero.pos.distance_to(auto_foe.pos) <= hero.base.reach + stat(hero, "reach") + 160.0:
							attack(auto_foe.pos, auto_foe)
			else:
				if u.has("master") or u.player:
					var recovery := stat(u,"regen")
					if recovery>0.0: Core.restore(u,recovery*TICK)
				if u==dummy and opponent:
					if not opponent.action.is_empty() or opponent.state.get("channel_until",0)>clock: continue
				if (u==dummy and counter) or u.get("auto",false) or has(u,"嘲讽") or has(u,"倒戈"):
					_auto(u)
		if ticks % 6 == 0:
			Gear.on_pulse(self)
			Kits.pulse(self)
			for i in range(units.size() - 1, 1, -1):
				if not alive(units[i]): units.remove_at(i)
		for i in range(visuals.size() - 1, -1, -1):
			if visuals[i].start + visuals[i].duration < clock: visuals.remove_at(i)


func _auto(u: Dictionary) -> void:
	if disabled(u) or has(u, "缴械") or u.base.high <= 0: return
	var hidden := [hero] if has(hero,"幽灵漫步") or has(hero,"隐身") else []
	var v := hero if has(u,"嘲讽") and alive(hero) else nearest(u.pos, 1 - u.team,99999,hidden)
	if has(u,"倒戈") and alive(u.turn_on): v = u.turn_on
	if u.has("hunt"): v = u.hunt if alive(u.hunt) else {}
	if v.is_empty(): return
	var diff: Vector2 = v.pos - u.pos
	u.dir = diff.normalized()
	var reach: float = u.base.reach + stat(u, "reach")
	if diff.length() > reach + EPS:
		if not has(u, "缠绕") and not u.get("static", false):
			walk_step(u,v.pos,speed(u)*TICK)
	elif clock >= u.ready:
		u.ready = clock + attack_period(u)
		strike(u, v)
