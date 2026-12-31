extends RefCounted
## Hooks for a single selected hero. Static helpers never retain the field.
const FIRE := Color("ff965c")
const ICE := Color("73dbff")
const NATURE := Color("89d889")
const DARK := Color("cd96ff")
const GOLD := Color("ffd671")
const BLOOD := Color("ff726a")


func start(_f) -> void:
	pass


func commands(_f, _s: Array) -> void:
	pass


func allow(_f, _o: Dictionary) -> bool:
	return true


func cast(_f, o: Dictionary) -> void:
	push_error("Unregistered command " + o.id)


func attack(_f, _source: Dictionary, _v: Dictionary, value: float) -> float:
	return value


func landed(_f, _source: Dictionary, _v: Dictionary, _amount: float) -> void:
	pass


func incoming(_f, _v: Dictionary, value: float, _source: Dictionary, _kind: int) -> float:
	return value


func hit(_f, _v: Dictionary, _value: float, _source: Dictionary, _kind: int, _label: String) -> void:
	pass


func death(_f, _v: Dictionary, _source: Dictionary) -> void:
	pass


func enemy_spell(_f,_caster:Dictionary,_cost:float) -> void:
	pass


func pulse(_f) -> void:
	pass


static func setup(s: Array, types: String, tips: Array) -> void:
	for i in 4:
		s[i].tip = tips[i]
		match types[i]:
			"s":
				s[i].target = "self"
				s[i].reach = 0
			"g": s[i].target = "ground"
			"f":
				s[i].target = "facing"
				s[i].reach = 0
			"a": s[i].target = "ally"
			"b": s[i].target = "any"


static func dot(f, u: Dictionary, count: int, interval: float, amount: float, text: String, kind := 0, first := -1.0) -> void:
	f.every(count, interval, func(g):
		if g.alive(u): g.hit(u, amount, text, kind)
	, first)


static func slow(f, u: Dictionary, text: String, time: float, movement: float, attack_speed := 0.0) -> void:
	if not f.has(u, "魔免"):
		f.buff(u, text, time, {"move":-movement, "ias":-attack_speed})


static func drain(u: Dictionary, amount: float) -> float:
	var value := minf(u.mp, amount)
	u.mp -= value
	return value


static func clone(f, label: String, pos: Vector2, duration: float, outgoing: float, taken: float) -> Dictionary:
	var u: Dictionary = f.summon(label, 0, pos, f.hero.max_hp, 1, duration)
	u.base = f.hero.base.duplicate()
	u.hp = f.hero.hp
	u.armor = f.hero.armor
	u.mp = f.hero.mp
	u.max_mp = f.hero.max_mp
	u.level = f.level
	u.code = f.code
	u.auto = true
	u.kind = "幻象"
	f.buff(u, "幻象", duration, {"attack":outgoing - 1.0, "taken":taken - 1.0})
	return u


static func reset_cooldown(f, id: String) -> void:
	f.cooldowns.erase(id)


static func roll(f, percent: float) -> bool:
	return f.random.randf() * 100.0 < percent


static func channel(f, duration: float, count: int, interval: float, effect: Callable, first := -1.0) -> void:
	var token: int = f.state.get("channel_number",0) + 1
	f.state.channel_number = token
	f.state.channel_until = f.clock + duration
	f.every(count, interval, func(g):
		if g.alive(g.hero) and g.state.channel_number == token and not g.disabled(g.hero):
			effect.call(g)
	,first)


static func hold(f, u: Dictionary, tag: String, duration: float) -> void:
	f.disable(u,duration,tag,true)
	if not f.state.has("holds"): f.state.holds = []
	if u.buffs.has(tag):
		f.state.holds.append({"unit":u,"tag":tag,"effect":u.buffs[tag]})


static func walk_line(f, origin: Vector2, dir: Vector2, length: float, width: float,
		speed: float, tint: Color, effect: Callable, first_only := false, team := 1) -> void:
	var path := {"seen":[], "ended":false}
	f.fx("wave",origin,origin+dir*length,width,tint,length/speed)
	var steps := ceili(length / minf(50.0,width*0.6))
	for i in range(1,steps+1):
		var offset := length * i / steps
		f.after(offset / speed,func(g):
			if path.ended: return
			var p := origin+dir*offset
			var candidates: Array = g.around(p,width,team)
			candidates.sort_custom(func(a,b): return p.distance_squared_to(a.pos)<p.distance_squared_to(b.pos))
			for v in candidates:
				if v == g.hero or v in path.seen or g.has(v,"无敌"): continue
				path.seen.append(v)
				effect.call(g,v,p)
				if first_only:
					path.ended = true
					return
		)


static func shift(f, v: Dictionary, to: Vector2, duration: float) -> void:
	var start: Vector2 = v.pos
	var steps := maxi(1,ceili(duration*30))
	for i in range(1,steps+1):
		var ratio := float(i)/steps
		f.after(duration*ratio,func(g):
			if g.alive(v): v.pos = start.lerp(to,ratio)
		)


static func attribute(u: Dictionary, key: String, amount: int) -> void:
	if not amount: return
	var val := maxi(1-int(u.base[key]),amount)
	u.base[key] += val
	if key=="str":
		u.max_hp += 19*val
		u.hp = clampf(u.hp+19*val,1,u.max_hp) if u.hp>0 else 0
		u.base.hp_regen += val*0.03
	elif key=="int":
		u.max_mp += 13*val
		u.mp = clampf(u.mp+13*val,0,u.max_mp)
		u.base.mp_regen += val*0.04
	elif key=="agi":
		u.armor += val*0.14
	if u.player and u.attribute==key:
		u.base.low += val
		u.base.high += val


static func on_off(f, name: String, mods := {}) -> bool:
	if f.has(f.hero,name):
		f.hero.buffs.erase(name)
		return false
	f.buff(f.hero,name,99999,mods)
	return true


static func crit(f, source: Dictionary, amount: float, percent: float, multiplier: float) -> float:
	if roll(f,percent):
		f.floating(source,"暴击 ×%.1f" % multiplier,BLOOD)
		return amount*multiplier
	return amount


static func creep(f, team: int, where: Vector2, radius := 99999.0) -> Dictionary:
	for u in f.around(where,radius,team):
		if not u.player and u.kind=="单位" and not u.get("static",false): return u
	return {}


static func bench_creep(f, team := 0) -> void:
	var pos: Vector2 = Vector2(-95,-135) if team == 0 else f.dummy.pos+Vector2(70,110)
	var u: Dictionary = f.summon("近战兵",team,pos,550,21,99999)
	u.armor = 2


static func heroes(f, at: Vector2, radius: float, team := 1) -> Array:
	var result := []
	for u in f.around(at,radius,team):
		if u.player: result.append(u)
	return result


static func projectile(f, start: Vector2, v: Dictionary, speed: float, color: Color, effect: Callable) -> void:
	if not f.alive(v): return
	var travel: float = start.distance_to(v.pos)/speed
	f.fx("shot",start,v.pos,24,color,travel)
	f.after(travel,func(g):
		if g.alive(v): effect.call(g,v)
	)


static func ward(f, label: String, p: Vector2, hp: float, damage: float, time: float,
		reach := 600.0, bat := 1.5, immune := true) -> Dictionary:
	var w: Dictionary = f.summon(label,0,p,hp,damage,time,reach,bat)
	w.auto = true
	w.static = true
	if immune: f.buff(w,"魔免",time)
	return w


static func aura(f, tag: String, radius: float, mods: Dictionary, team := 0, duration := 0.3) -> void:
	if not f.alive(f.hero): return
	for u in f.around(f.hero.pos,radius,team):
		f.buff(u,tag,duration,mods)


static func consume_charge(f, skill: Dictionary, limit: int, time: float) -> void:
	var id: String = skill.id
	if not f.state.has(id): f.state[id] = {"stock":limit,"next":0.0}
	var ammo: Dictionary = f.state[id]
	if ammo.stock==limit: ammo.next = f.clock+time
	ammo.stock -= 1
	f.cooldowns[id] = ammo.next if ammo.stock==0 else f.clock
	f.after(ammo.next+time*(limit-ammo.stock-1)-f.clock,func(g):
		ammo.stock += 1
		ammo.next += time
		g.refresh_commands()
	)


static func stock(f, s: Dictionary, maximum: int) -> void:
	var amount: int = f.state.get(s.id,{}).get("stock",maximum)
	s.label += " ×%d" % amount
	s.cd = 0


static func orb(f, target: Dictionary, extra := 0.0) -> void:
	f.hero.ready = f.clock + f.attack_period(f.hero)
	f.strike(f.hero,target,extra)


static func random_unit(f, pool: Array) -> Dictionary:
	return {} if pool.is_empty() else pool[f.random.randi_range(0,pool.size()-1)]


static func arrows(f, source: Dictionary, main: Dictionary, range_max: float, limit: int, factor := 1.0) -> void:
	for u in f.enemies_of(source,range_max):
		if u==main: continue
		var power: float = f.attack_damage(source,f.random.randi_range(source.base.low,source.base.high))*factor
		projectile(f,source.pos,u,1000,GOLD,func(g,v): g.hit(v,power,"分裂攻击",1,source))
		limit -= 1
		if limit<=0: break


static func cleave(f, center: Dictionary, radius: float, raw: float, name: String) -> void:
	for u in f.around(center.pos,radius):
		if u!=center: f.hit(u,raw,name,2)


static func fell_tree(f,tree:Vector2) -> void:
	if tree not in f.state.trees: return
	f.state.trees.erase(tree)
	for side in f.spell_sets():
		side.state.eyes.erase(tree)
		if tree in side.state.get("sprout",{}).get("ring",[]):
			for u in side.state.sprout.caught: u.buffs.erase("发芽")


static func tree_near(f,at:Vector2,radius:float) -> Vector2:
	var best := Vector2.INF
	for p in f.state.get("trees",[]):
		if at.distance_to(p)<=radius:
			radius = at.distance_to(p)
			best = p
	return best


static func purge(u: Dictionary) -> void:
	for key in u.buffs.keys():
		var info: Dictionary = u.buffs[key].mods
		if key in ["眩晕","冻结","缠绕","睡眠","沉默","变羊","缴械","减速","虚无"] or info.get("move",0)<0 or info.get("ias",0)<0 or info.get("armor",0)<0:
			u.buffs.erase(key)


static func roll_stun(f, v:Dictionary, chance:float, damage:float, duration:float, label:String, kind:=1) -> void:
	if roll(f,chance):
		f.hit(v,damage,label,kind)
		f.disable(v,duration,"眩晕",true)


static func timed_area(f, at:Vector2, delay:float, radius:float, tag:String, power:float,
		stun:float, tint:Color, kind:=0) -> void:
	f.fx("warn",at,at,radius,tint,delay)
	f.after(delay,func(g): g.area(at,radius,power,tag,kind,stun,tint))


static func companion(f,label:String,p:Vector2,hp:int,low:int,high:int,seconds:float,
		reach:float,bat:float,armor:float,speed:int) -> Dictionary:
	var u: Dictionary = f.summon(label,0,p,hp,low,seconds,reach,bat)
	u.base.high = high
	u.base.speed = speed
	u.armor = armor
	u.auto = true
	u.master = f.hero
	return u


static func controlled(f) -> Array:
	var result := []
	for u in f.units:
		if f.alive(u) and u.get("master",{})==f.hero and u.team==0: result.append(u)
	return result


static func convert_creep(f,v:Dictionary,hp:float,limit:int) -> void:
	if limit>0:
		var pets := controlled(f)
		if pets.size()>=limit: pets[0].hp = 0
	v.team = 0
	v.auto = true
	v.master = f.hero
	v.max_hp += hp
	v.hp += hp
	v.erase("hunt")
	f.fx("ring",v.pos,v.pos,155,NATURE)


static func fodder(f,o:Dictionary,team:int) -> bool:
	var v: Dictionary = o.victim
	if v.player or v.get("static",false):
		v = creep(f,team,o.point)
		if v.is_empty(): return f.fail("需要小兵 · 请启用群体并重置")
		o.victim = v
		o.point = v.pos
	return true
