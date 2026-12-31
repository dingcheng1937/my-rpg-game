extends RefCounted

const Core = preload("res://combat/core.gd")
## Wilderness telegraphs and hit tests share their geometry. Only the archer
## tracks during the wind-up, and even that aim freezes before the shot.
const RUSH_WIDTH := 26.0
const SHOT_WIDTH := 17.0
const SHOT_RANGE := 335.0
const SHOT_LOCK := 0.65
const RUNE_RADIUS := 78.0
const RING_SAFE := 86.0
const RING_RADIUS := 184.0
const HEAL_RANGE := 260.0
# Only telegraphed hits. Rush shares damage with basic attacks, and
# healing shares spell_power with offensive spells.
const ELITE_THREAT_SCALE := 1.5
const VETERAN_LEVEL := 8
const VETERAN_THREAT_SCALE := 3.0
const VETERAN_RUNE_BONUS := 100.0
const VETERAN_CAST_GAP := 2.6
const REACH := {"rush":192.0, "snipe":SHOT_RANGE, "heal":HEAL_RANGE, "curse":245.0, "slam":165.0}
const WINDUP := {"rush":0.95, "snipe":1.85, "heal":1.85, "curse":1.55, "slam":1.9}
const Items = preload("res://scenes/hunt/items.gd")
const CAPTAINS := {
	"boss":   {"name":"裂地领主", "item":62, "skill":"重击 / 冲锋", "tip":"侧移躲冲锋，震环贴身"},
	"guard":  {"name":"铁壁骑士", "item":42, "skill":"冲锋 / 重击", "tip":"绕开冲锋，近身躲重击"},
	"sniper": {"name":"逐影射手", "item":40, "skill":"狙击 / 魔爆", "tip":"借树挡枪，近身躲紫圈"},
	"caster": {"name":"灰烬先知", "item":23, "skill":"魔爆 / 狙击", "tip":"出圈后留意远程狙击"},
	"healer": {"name":"荆棘祭司", "item":48, "skill":"救援 / 魔爆", "tip":"打断治疗，留意脚下"},
}


static func equip_captain(u: Dictionary) -> void:
	var role: Dictionary = CAPTAINS[u.kind]
	u.champion = true
	u.name = role.name
	u.hero_skill = role.skill
	u.hero_tip = role.tip
	u.hero_item = role.item
	var mods := Items.mods(u.hero_item)
	u.max_hp += mods.get("hp",0)
	u.hp = u.max_hp
	u.armor += mods.get("armor",0)
	u.dmg += mods.get("dmg",0)
	u.period /= 1.0 + mods.get("ias",0) / 100.0


static func feet(b) -> Vector2:
	var h: Dictionary = b.hero
	if b.leaping():
		return h.pos.lerp(h.aim, 1.0 - h.cast_left / h.cast_time)
	return h.pos


static func patient(group: Dictionary, healer: Dictionary) -> Dictionary:
	var best := {}
	var ratio := 0.85
	for u in group.members:
		if u.hp <= 0 or u.id == healer.id: continue
		var fraction: float = u.hp / u.max_hp
		if fraction < ratio:
			ratio = fraction
			best = u
	return best


# Pick a response before the warning begins. A captain never changes the
# advertised shape mid-cast, and both skills share one cooldown.
static func choose(b, u: Dictionary, group: Dictionary) -> String:
	if not group.elite: return u.special
	# A critical save takes precedence, but only reserve a cast if the healer
	# is actually able to act now. Silencing it must not freeze the squad.
	if u.kind != "healer":
		for ally in group.members:
			if ally.kind != "healer" or not _ready(b,ally): continue
			var wounded := patient(group,ally)
			if wounded.is_empty() or wounded.hp > wounded.max_hp * 0.35: continue
			if ally.pos.distance_to(wounded.pos) <= HEAL_RANGE and not b.is_blocked(ally.pos,wounded.pos):
				return ""
	# After a charge, let the sharpshooter fire down the escape lane first.
	if group.get("cover_until",0.0) > b.clock and u.kind != "sniper":
		for ally in group.members:
			if ally.kind != "sniper" or not _ready(b,ally): continue
			if ally.pos.distance_to(b.hero.pos) > SHOT_RANGE or b.is_blocked(ally.pos,b.hero.pos): continue
			if u.kind != "healer" or patient(group,u).is_empty(): return ""
	if not u.get("champion",false): return u.special
	var distance: float = u.pos.distance_to(feet(b))
	match u.kind:
		"boss":
			if distance > REACH.slam: return "rush"
		"guard":
			if distance < 70 or u.get("item_root",0.0)>0: return "slam"
		"sniper":
			if distance < 105 and b.hero.immune <= 0: return "curse"
		"caster":
			if distance > REACH.curse or b.hero.immune > 0: return "snipe"
		"healer":
			if patient(group,u).is_empty() and b.hero.immune <= 0: return "curse"
	return u.special


static func _ready(b, u: Dictionary) -> bool:
	return u.hp > 0 and u.stun <= 0 and u.recovery <= 0 and u.cast == "" and u.next_cast <= b.clock and u.get("item_silence",0.0) <= 0


static func _screen(b, u: Dictionary, group: Dictionary, dt: float) -> bool:
	# One free guard steps between an exposed backliner and the player.
	# Other guards can continue closing rather than all abandoning the fight.
	if u.pos.distance_to(b.hero.pos) <= u.range or u.get("item_root",0.0)>0: return false
	var escort := {}
	for ally in group.members:
		if ally.hp <= 0: continue
		if ally.kind=="guard" and ally.id < u.id and ally.cast=="" and ally.stun<=0: return false
		if ally.cast not in ["heal","snipe"]: continue
		if ally.pos.distance_to(b.hero.pos) > 235: continue
		escort = ally
	if escort.is_empty(): return false
	var goal: Vector2 = b.hero.pos.move_toward(escort.pos, u.range*0.75)
	b._walk(u,goal,u.speed*1.15,dt)
	return true


## Walk into line of sight to heal a wounded ally instead of chasing the player.
## Snipers get a short, infrequent retreat so a melee player can still catch one.
static func reposition(b, u: Dictionary, dt: float) -> bool:
	var group: Dictionary = b._by_squad[u.squad_id]
	if u.kind == "guard" and group.elite and _screen(b,u,group,dt): return true
	if u.kind == "healer" and u.next_cast <= b.clock and u.get("item_silence",0.0) <= 0:
		var ally: Dictionary = b._patient(u)
		if not ally.is_empty() and (u.pos.distance_to(ally.pos) > HEAL_RANGE or b.is_blocked(u.pos,ally.pos)):
			b._walk(u, ally.pos, u.speed, dt)
			return true
	if u.kind != "sniper" or u.get("item_root",0.0) > 0: return false
	if b.clock >= u.get("retreat_at",0.0) and u.pos.distance_to(b.hero.pos) < 105.0:
		var away: Vector2 = b.hero.pos.direction_to(u.pos)
		u.retreat_at = b.clock + 4.5
		u.retreat_end = b.clock + 0.58
		u.retreat_to = b._outside(u.pos + away.rotated(0.45 if u.id%2 else -0.45) * 88.0, u.pos)
	if b.clock < u.get("retreat_end",0.0) and u.pos.distance_to(u.retreat_to) > 2.0:
		b._walk(u, u.retreat_to, u.speed * 1.8, dt)
		return true
	if group.elite and b.clock < group.get("flank_until",0.0) and u.next_cast <= group.spell_at:
		var side: Vector2 = group.charge_dir.orthogonal()
		if side.dot(u.pos-b.hero.pos) < 0: side = -side
		var goal: Vector2 = b._outside(b.hero.pos+side*175.0,u.pos)
		if u.pos.distance_to(goal) > 20:
			b._walk(u,goal,u.speed*1.25,dt)
			return true
	return false


## Clip a straight lane at the first obstacle. A rushing guard also needs room
## for its footprint. Advance never routes around rocks after committing.
static func lane_end(b, start: Vector2, dir: Vector2, length: float, clearance: float) -> Vector2:
	var limit := length
	for o in b.obstacles:
		var offset: Vector2 = o.pos - start
		var r: float = o.radius + clearance
		var along := offset.dot(dir)
		if along <= 0 or along >= limit + r: continue
		var side := offset.cross(dir)
		if absf(side) >= r: continue
		limit = minf(limit, maxf(0.0, along - sqrt(r*r - side*side)))
	return start + dir * limit


static func begin(b, u: Dictionary, group: Dictionary, victim: Dictionary, skill: String) -> bool:
	if victim.is_empty(): return false
	var target: Vector2 = victim.pos if skill == "heal" else feet(b)
	var distance: float = u.pos.distance_to(target)
	if distance > REACH[skill] or b.is_blocked(u.pos,target): return false
	var dir: Vector2 = u.pos.direction_to(target)
	if dir.is_zero_approx(): dir = u.dir
	match skill:
		"rush":
			if distance < 70 or u.get("item_root",0.0) > 0: return false
			# At map edges stop at the target. Clamping each component of
			# the overshoot would turn a diagonal rush into a different line.
			var end := target + dir * 32.0
			var overshoot := end == end.clamp(b.FIELD_MARGIN,b.WORLD_SIZE-b.FIELD_MARGIN)
			target = lane_end(b,u.pos,dir,distance+32.0 if overshoot else distance,b.FOOT_CLEARANCE)
			if target.distance_to(u.pos) < distance-2: return false
			u.rushing = false
			u.rush_hit = false
		"snipe":
			u.retreat_end = 0.0
			target = lane_end(b,u.pos,dir,SHOT_RANGE,0.0)
		"slam":
			u.ring = u.kind == "boss" and u.hp <= u.max_hp * 0.5 and not u.get("ring",false)
			if u.ring: target = u.pos
	u.windup = -1.0
	u.cast = skill
	u.cast_time = WINDUP[u.cast]
	u.cast_left = u.cast_time
	u.cast_id = victim.id
	u.aim = target
	u.dir = dir
	u.next_cast = b.clock + (8.5 if u.boss else 11.0)
	group.spell_at = b.clock + (VETERAN_CAST_GAP if u.get("veteran",false) else b.Encounters.CAST_GAP)
	if group.elite and skill == "rush":
		group.charge_dir = dir
		group.flank_until = group.spell_at
		group.cover_until = group.spell_at + 0.65
	b.cue.emit("warn",u.pos,u.aim,u.cast_left)
	b.item_effects.on_threat(b,u)
	return true


static func _finish(b, u: Dictionary, rest: float, exposed := false) -> void:
	b._cancel(u)
	u.recovery = rest
	if exposed: u.exposed_until = b.clock + rest


static func _rush(b, u: Dictionary, dt: float) -> void:
	if u.get("item_root",0.0) > 0:
		_finish(b,u,0.95,true)
		return
	if not u.rushing:
		u.cast_left -= dt
		if u.cast_left > b.EPS: return
		u.rushing = true
		u.cast_time = u.pos.distance_to(u.aim) / 640.0
		u.cast_left = u.cast_time
	var from: Vector2 = u.pos
	u.pos = from.move_toward(u.aim,640.0*dt)
	Core.tick_status(u, "cast_left", dt)
	var hero := feet(b)
	if not u.rush_hit and Geometry2D.get_closest_point_to_segment(hero,from,u.pos).distance_to(hero) <= RUSH_WIDTH:
		u.rush_hit = true
		b._hurt(u.dmg * u.get("threat_scale",1.0), u.name+"冲锋" if u.get("champion",false) else "盾卫冲锋", false)
	if u.cast_left <= b.EPS:
		u.rushing = false
		_finish(b,u,1.05,true)


static func advance(b, u: Dictionary, dt: float) -> void:
	if u.cast == "rush":
		_rush(b,u,dt)
		return
	var hero := feet(b)
	if u.cast == "heal":
		var ally: Dictionary = b.enemy(u.cast_id)
		if ally.is_empty() or u.pos.distance_to(ally.pos) > HEAL_RANGE or b.is_blocked(u.pos,ally.pos):
			_finish(b,u,0.5)
			return
		u.aim = ally.pos
		u.dir = u.pos.direction_to(ally.pos)
	elif u.cast == "snipe" and u.cast_left > SHOT_LOCK:
		if u.pos != hero: u.dir = u.pos.direction_to(hero)
		u.aim = lane_end(b,u.pos,u.dir,SHOT_RANGE,0.0)
	u.cast_left -= dt
	if u.cast_left > b.EPS: return
	var power: float = u.spell_power
	if u.cast == "curse" and u.get("veteran",false): power += VETERAN_RUNE_BONUS
	var damage: float = power * u.get("threat_scale",1.0)
	match u.cast:
		"heal":
			var ally: Dictionary = b.enemy(u.cast_id)
			var amount := minf(ally.max_hp-ally.hp, u.spell_power)
			Core.restore(ally, amount)
			if amount > 0: b.cue.emit("heal",ally.pos,ally.pos,amount)
		"snipe":
			var hit := Geometry2D.get_closest_point_to_segment(hero,u.pos,u.aim).distance_to(hero) <= SHOT_WIDTH
			if b.is_blocked(u.pos,hero) and absf(u.dir.cross(hero-u.pos)) <= SHOT_WIDTH:
				b.blocked_shots += 1
				b.cue.emit("block",hero,hero,0.0)
				hit = false
			b.cue.emit("snipe",u.pos,hero if hit else u.aim,damage)
			if hit: b._hurt(damage,"物理狙击",false)
		"curse":
			b.cue.emit("curse",u.pos,u.aim,damage)
			if hero.distance_to(u.aim) <= RUNE_RADIUS:
				b._hurt(damage,"魔法爆发",true)
		"slam":
			var radius: float = RING_RADIUS if u.ring else b.SLAM_RADIUS
			var distance := hero.distance_to(u.aim)
			b.cue.emit("slam",u.pos,u.aim,radius)
			if not b.hero.get("item_cyclone",false) and distance <= radius and (not u.ring or distance >= RING_SAFE):
				var source := "首领震环" if u.ring else ("首领重击" if u.kind=="boss" else "骑士重击")
				b._hurt(damage,source,false)
				if b.hero.hp > 0:
					if hero != b.hero.pos: b.hero.pos = b._outside(hero,b.hero.pos)
					b.hero.stun = 0.7
					b._cancel(b.hero)
			_finish(b,u,1.05,true)
			return
	_finish(b,u,0.7)
