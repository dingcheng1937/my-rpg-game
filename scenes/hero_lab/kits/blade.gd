extends "res://scenes/hero_lab/kits/kit.gd"

## Yurnero and Meepo. Spawned duplicates remain individual combat actors.
func start(f) -> void:
	if f.code != "H00I": return
	var n: int = f.ranks[3]
	if n == 0: return
	for i in (n + int(f.scepter)):
		var where := Vector2(90 if i%2==0 else -90, 122 if i<2 else -122)
		var u := clone(f, "地卜师 %d" % (i+2), where, 99999, 1, 1)
		u.kind = "地卜师"
		u.auto = false
		u.index = i+2
	f.hero.index = 1


func commands(f, s: Array) -> void:
	if f.code == "Nbbc":
		setup(s,"sgsu",[
			"持续 5 秒，魔法免疫。每 0.25 秒伤害周围单位，可以移动。",
			"召唤治疗守卫，持续 25 秒。附近友军每秒按最大生命恢复。",
			"普攻有 20 / 25 / 30 / 35% 几率造成双倍伤害。",
			"每 0.4 秒跳向附近目标。每斩 200–225 物理伤害。神杖多斩 3 次。"])
		s[0].point = 0.01
		if f.scepter: s[3].cd = 70
	else:
		setup(s,"ggss",[
			"投出网，落地后束缚范围内的敌人 2 秒。",
			"持续施法后传送到离落点最近的地卜师，起点和终点各结算一次。",
			"普通攻击附加 2 秒减速和持续伤害，多个分身能叠加。",
			"分身共用生死。选择齐攻让分身出击，再按一次让它们停手。神杖额外增加一个分身。"])
		s[1].point = 0.0
		if f.ranks[3]:
			f.extra("pack", "停手" if f.state.get("order",false) else "齐攻", "G", 1, 0, 0)
			s[-1].target = "self"
			f.extra("poof", "集体忽悠", "D", f.ranks[1], 0, s[1].cd)
			s[-1].target = "self"


func allow(f, o: Dictionary) -> bool:
	if f.has(f.hero,"无敌斩"): return f.fail("无敌斩进行中")
	if f.has(f.hero,"剑刃风暴"): return f.fail("旋转中只能移动或攻击")
	return true


func cast(f, o: Dictionary) -> void:
	var n: int = o.rank
	var p: Vector2 = o.point
	match o.id:
		"A05G":
			f.buff(f.hero, "魔免",5.0)
			f.buff(f.hero, o.name,5.0)
			f.every(20,0.25,func(g):
				if g.alive(g.hero): g.area(g.hero.pos,275,15+5*n,"剑刃风暴",0,0,GOLD)
			,0.0)
		"A047":
			var ward: Dictionary = f.summon("治疗守卫",0,p,1,0,25.01)
			f.every(25,1.0,func(g):
				if g.alive(ward):
					g.fx("ring",ward.pos,ward.pos,500,NATURE)
					for v in g.around(ward.pos,500,0):
						g.heal(v,(n+1)*0.01*v.max_hp)
			)
		"A0M1":
			var count := 3*n + (3 if f.scepter else 0)
			f.buff(f.hero,"无敌",count*0.4)
			f.buff(f.hero,"无敌斩",count*0.4)
			for index in count:
				f.after(index*0.4,func(g):
					var pool: Array = g.around(g.hero.pos,450)
					if pool.is_empty():
						g.hero.buffs.erase("无敌")
						g.hero.buffs.erase("无敌斩")
						return
					if not g.has(g.hero,"无敌斩"): return
					var v: Dictionary = o.victim if index==0 else pool[g.random.randi_range(0,pool.size()-1)]
					var origin: Vector2 = g.hero.pos
					g.hero.pos = v.pos + Vector2.from_angle(g.random.randf()*TAU) * 100.0
					g.hero.dir = g.hero.pos.direction_to(v.pos)
					g.fx("slash",origin,v.pos,44,GOLD)
					g.hit(v,g.random.randf_range(200,225),"无敌斩",1)
					if index>0 and g.clock + g.EPS >= g.hero.ready and g.alive(v):
						g.strike(g.hero,v)
						g.hero.ready = g.clock + g.attack_period(g.hero)
				)
		"A0NB":
			var duration := maxf(0.035,ceilf((o.origin.distance_to(p)-35.0)/30.0)*0.035)
			f.fx("shot",o.origin,p,20,NATURE,duration)
			f.after(duration,func(g):
				g.fx("ring",p,p,245,NATURE)
				for v in g.around(p,245): g.disable(v,2.0,"缠绕")
			)
		"A0N8":
			var dest: Dictionary = f.hero
			for u in f.units:
				if u.kind == "地卜师" and p.distance_to(u.pos)<p.distance_to(dest.pos): dest = u
			channel(f,1.5,1,1.5,func(g): poof(g,g.hero,dest,n))
		"poof":
			for u in f.units:
				if u.kind == "地卜师" and u.mp>=80:
					u.mp -= 80
					f.after(1.5, func(g): poof(g,u,g.hero,n))
		"pack":
			f.state.order = not f.state.get("order",false)
			for u in f.units:
				if u.kind == "地卜师": u.auto = f.state.order


static func poof(f, u: Dictionary, dest: Dictionary, n: int) -> void:
	if not f.alive(u) or not f.alive(dest) or f.disabled(u): return
	f.area(u.pos,400,60+20*n,"忽悠起点",0,0,GOLD)
	u.pos = dest.pos
	f.area(u.pos,400,60+20*n,"忽悠落点",0,0,GOLD)


func attack(f, source: Dictionary, v: Dictionary, value: float) -> float:
	if source == f.hero and f.code == "Nbbc":
		if f.has(source,"剑刃风暴") and not f.has(v,"魔免"): return 0
		if f.ranks[2]>0 and roll(f,15+5*f.ranks[2]):
			f.floating(source,"剑舞",GOLD)
			return value*2
	return value


func landed(f, source: Dictionary, v: Dictionary, _amount: float) -> void:
	if f.code=="H00I" and source.has("index") and f.ranks[2]>0:
		var n: int = f.ranks[2]
		var key := "地之突袭 " + str(source.index)
		slow(f,v,key,2.0,n*0.05)
		if not v.has("geo"): v.geo = {}
		var mark: float = f.clock
		v.geo[key] = mark
		f.every(2,1.0,func(g):
			if v.geo[key] == mark: g.hit(v,7*n,key)
		)


func death(f, v: Dictionary, _source: Dictionary) -> void:
	if f.code=="H00I" and (v == f.hero or v.kind=="地卜师"):
		for u in f.units:
			if u == f.hero or u.kind=="地卜师": u.hp = 0
		f.note("分则能成 · 所有地卜师阵亡",BLOOD)
