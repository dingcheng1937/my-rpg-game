extends "res://scenes/hero_lab/kits/kit.gd"

## Decimal digits give the counts of Quas, Wex and Exort respectively.
const SPELLS := {
	300:["A0VZ","急速冷却","Y",100,20,1000,"unit"],
	210:["A0XL","幽灵漫步","V",200,35,0,"self"],
	201:["A0VP","寒冰之墙","G",175,25,0,"facing"],
	120:["A0VK","强袭飓风","X",150,30,2000,"ground"],
	111:["A0VM","超震声波","B",200,40,1000,"ground"],
	102:["A0VO","熔炉精灵","F",75,30,0,"self"],
	12:["A0VN","混沌陨石","D",200,55,700,"ground"],
	21:["A0VQ","灵动迅捷","Z",45,15,650,"ally"],
	3:["A0VG","阳炎冲击","T",175,30,99999,"ground"],
	30:["A0VS","电磁脉冲","C",125,30,950,"ground"],
}


func commands(f, s: Array) -> void:
	setup(s,"ssss",[
		"每颗冰球每级 +1 生命回复。冰冰冰 急速冷却，冰冰雷 幽灵漫步，冰冰火 寒冰之墙。",
		"每颗雷球每级 +2 攻速、+1% 移速。雷雷雷 电磁脉冲，雷雷冰 强袭飓风，雷雷火 灵动迅捷。",
		"每颗火球每级 +3 攻击。火火火 阳炎冲击，火火冰 熔炉精灵，火火雷 混沌陨石。",
		"最近三颗球决定法术，顺序不限。冰雷火 超震声波。保留最近两个法术，按 5、6 施放。"])
	for i in 4: s[i].point = 0
	if f.scepter:
		s[3].cost = 0
		s[3].cd = [16,8,4,2][maxi(0,s[3].rank-1)]
	for code in f.state.invoked:
		var spell: Array = SPELLS[code]
		f.extra(spell[0],spell[1],spell[2],1,spell[3],spell[4],spell[5])
		s[-1].target = spell[6]
		if spell[6] == "ally": s[-1].reach = 0


func allow(f, o: Dictionary) -> bool:
	if o.slot == 3 and f.state.orbs.size() < 3: return f.fail("先选三颗元素球，再祈唤")
	return true


func cast(f, o: Dictionary) -> void:
	var q: int = f.ranks[0]
	var w: int = f.ranks[1]
	var e: int = f.ranks[2]
	var orbs: Array = f.state.orbs
	if o.slot >= 0 and o.slot < 3:
		orbs.append(o.slot)
		if orbs.size() > 3: orbs.pop_front()
		f.buff(f.hero,"元素",99999,{"regen":orbs.count(0)*q, "ias":orbs.count(1)*w*2,
			"move":orbs.count(1)*w*0.01, "dmg":orbs.count(2)*e*3})
		var seq := ""
		for index in orbs: seq += ["冰","雷","火"][index]
		f.note("当前元素   "+seq,[ICE,DARK,FIRE][o.slot])
		return
	if o.slot == 3:
		var next := 100*orbs.count(0)+10*orbs.count(1)+orbs.count(2)
		var pair: Array = f.state.invoked
		pair.erase(next)
		pair.push_front(next)
		if pair.size()>2: pair.pop_back()
		f.note("元素祈唤   "+SPELLS[next][1],GOLD)
		return
	var v: Dictionary = o.victim
	var p: Vector2 = o.point
	var name: String = o.name
	f.hero.buffs.erase("幽灵漫步")
	match o.id:
		"A0VZ":
			if f.has(v,"魔免"): return
			f.buff(v,name,2.5+0.5*q)
			freeze(f,v,q)
		"A0XL":
			f.buff(f.hero,name,100,{"move":0.1*w-0.4})
		"A0VP":
			var at: Vector2 = o.origin + o.dir*225.0
			var side: Vector2 = o.dir.orthogonal()
			var duration := 1.5+1.5*q
			for i in range(-7,8):
				var cell: Vector2 = at+side*80*i
				f.fx("ring",cell,cell,53,ICE,duration)
			f.every(15+15*q,0.1,func(g):
				for u in g.around(at,670):
					var projection: float = clampf((u.pos-at).dot(side),-560,560)
					if u.pos.distance_to(at+side*projection)>105: continue
					slow(g,u,name,2.0,0.2*q)
					g.hit(u,0.6*e,name)
			)
		"A0VK","A0VM":
			var tornado: bool = o.id=="A0VK"
			var length := 400+400*w if tornado else 1000
			var speed := 1000 if tornado else 1100
			var width := 225 if tornado else 175
			f.fx("wave",o.origin,o.origin+o.dir*length,width,ICE,float(length)/speed)
			for u in f.around(o.origin,length+width):
				var x := clampf((u.pos-o.origin).dot(o.dir),0,length)
				f.after(x/speed,func(g):
					if not g.alive(u) or g.has(u,"魔免") or u.pos.distance_to(o.origin+o.dir*x)>width: return
					if tornado:
						var hang := 0.5+0.3*q
						g.disable(u,hang,"吹起")
						g.after(hang,func(h): h.hit(u,70+45*w,name))
					else:
						g.hit(u,40*e,name)
						g.disable(u,0.25*q)
						g.disable(u,0.25*q+0.5+0.5*w,"缴械")
						g.every(5*q,0.05,func(h): u.pos += o.dir*8.0)
				)
		"A0VO":
			for u in f.units:
				if u.name==name: u.hp = 0
			for i in (2 if mini(q,e)>=4 else 1):
				var spirit: Dictionary = f.summon(name,0,o.origin+Vector2(30,80 if i==0 else -80),
					200+100*e,20+9*e,10+10*q,200+100*q,1.5)
				spirit.armor = e-1
				spirit.auto = true
				spirit.mp = 100+50*q
		"A0VN":
			var power := (80+35*e)*0.5
			var length := 325+175*w
			f.fx("warn",p,p,300,FIRE,1.3)
			for i in (1+floori(length/150.0)):
				var at: Vector2 = p + 150.0*i*o.dir
				f.after(1.3+0.5*i,func(g):
					g.fx("ring",at,at,300,FIRE,0.5)
					for u in g.around(at,300):
						g.hit(u,power,name)
						dot(g,u,3,1,power/5,"陨石灼烧")
				)
		"A0VQ":
			f.buff(f.ally(),name,9,{"ias":10+10*w,"dmg":10+10*e})
		"A0VG":
			f.fx("warn",p,p,200,FIRE,1.7)
			f.after(1.7,func(g):
				g.fx("ring",p,p,200,GOLD)
				var pool: Array = g.around(p,200).filter(func(u): return not g.has(u,"魔免"))
				for u in pool: g.hit(u,(37.5+62.5*e)/pool.size(),name,2)
			)
		"A0VS":
			f.fx("warn",p,p,700,DARK,2.9)
			f.after(2.9,func(g):
				g.fx("ring",p,p,700,DARK)
				for u in g.around(p,700):
					if g.has(u,"魔免") or g.has(u,"吹起"): continue
					var loss := drain(u,75*w+25)
					g.hit(u,loss*0.5,name,3)
					if u.player: g.heal(g.hero,loss*0.5,true)
			)


static func freeze(f, u: Dictionary, q: int) -> void:
	u.cold_ready = f.clock+0.8-0.0285*q
	f.disable(u,0.4)
	f.hit(u,7*q,"急速冷却")


func hit(f, u: Dictionary, value: float, _source: Dictionary, _kind: int, label: String) -> void:
	if label!="急速冷却" and value>10 and f.has(u,"急速冷却") and f.clock >= u.cold_ready:
		freeze(f,u,f.ranks[0])


func pulse(f) -> void:
	if f.has(f.hero,"幽灵漫步"):
		for v in f.around(f.hero.pos,400): slow(f,v,"幽灵漫步",2,0.15+0.05*f.ranks[0])


func landed(f, source: Dictionary, v: Dictionary, _amount: float) -> void:
	if source == f.hero: f.hero.buffs.erase("幽灵漫步")
	if source.name == "熔炉精灵" and source.mp >= 40:
		source.mp -= 40
		var stacks := mini(10,1+int(f.stat(v,"melt")))
		f.buff(v,"熔化",5,{"armor":-stacks,"melt":stacks})
