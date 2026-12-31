extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	if f.code=="O01F" and f.ranks[0] and f.ally()==f.hero:
		var mate: Dictionary = f.unit("H001",6,f.Book.ranks("H001",6),0,f.hero.pos+Vector2(-140,145))
		mate.hp *= 0.5
	pulse(f)


func pulse(f) -> void:
	var h: Dictionary = f.hero
	if f.code=="E02X":
		if f.copied and (not f.alive(h) or f.clock>=f.state.until):
			f.copied.stop()
			f.copied = null
			f.refresh_commands()
		if f.ranks[2] and f.alive(h):
			for ally in f.around(h.pos,900,0):
				f.buff(ally,"失效力场",0.3,{"resist":(1-ally.resist)*0.05*f.ranks[2]})
		return
	if f.state.has("tether"):
		var link: Dictionary = f.state.tether
		var v: Dictionary = link.ally
		var gap: float = h.pos.distance_to(v.pos)
		if not f.alive(v) or not f.alive(h) or (gap>925 and not link.pull) or (
				f.clock>=link.end and not f.has(h,"重定位") and not link.pull):
			untether(f)
		else:
			if link.pull:
				h.pos = h.pos.move_toward(v.pos,minf(100,maxf(0,gap-295)))
				link.pull = gap>395
			var life: float = h.hp-link.hp
			var mana: float = h.mp-link.mp
			if life>0 and life<h.max_hp*0.5: f.heal(v,life*1.5)
			if mana>0 and mana<h.max_mp*0.5: f.heal(v,mana*1.5,true)
			link.hp = h.hp
			link.mp = h.mp
			f.fx("strip",h.pos,v.pos,10,ICE,0.13)
			for u in f.around(h.pos,gap+100):
				if u in link.slowed: continue
				if h.pos==v.pos or Geometry2D.get_closest_point_to_segment(u.pos,h.pos,v.pos).distance_to(u.pos)<=100:
					link.slowed.append(u)
					slow(f,u,"联结减速",0.25+0.5*f.ranks[0],1.0,100)
	if f.has(h,"过载") and f.alive(h):
		if f.ticks%12==0:
			h.hp = maxf(1,h.hp*0.991)
			h.mp = maxf(1,h.mp*0.991)
		if f.state.has("tether"): f.buff(f.state.tether.ally,"过载分享",0.2,h.buffs["过载"].mods)


static func untether(f) -> void:
	f.state.tether.ally.buffs.erase("联结")
	f.state.tether.ally.buffs.erase("过载分享")
	f.hero.buffs.erase("联结")
	f.state.erase("tether")
	f.refresh_commands()


func allow(f,o:Dictionary) -> bool:
	if o.id=="A1TA" and o.victim==f.hero: return f.fail("联结需要另一名友军")
	if o.id=="A27H":
		if not f.state.has("stealable"): return f.fail("先按 F3 让靶子释放可窃取的技能")
		if o.victim!=f.state.stealable.actor: return f.fail("该目标没有施放可窃取的技能")
		if f.copied and f.state.stealable.id==f.state.borrowed: return f.fail("已经拥有该技能")
	if o.id in ["A27G","A27F"] and f.has(o.victim,"魔免"): return f.fail("目标魔免")
	return true


static func switch_command(s: Dictionary,id:String,title:String,mode:String,tip:String) -> void:
	s.id = id
	s.label = title
	s.tip = tip
	s.slot = -1
	s.cost = 0
	s.cd = 0
	s.point = 0
	s.reach = 0
	s.target = mode


static func borrow(f,record:Dictionary,n:int) -> void:
	if not f.alive(f.hero): return
	if f.copied: f.copied.stop()
	f.copied = f.Secondary.create(f,false,record.slot,record.rank)
	f.state.until = f.clock + 60*(n+2)
	f.state.borrowed = record.id
	f.state.index = f.Kits.RAZES.find(record.id) if record.id in f.Kits.RAZES else record.slot
	f.refresh_commands()
	f.note("窃取 "+record.label+" · 等级 "+str(record.rank),NATURE)


static func relay(f,from: Vector2,v:Dictionary,n:int,power:float,seen:Array) -> void:
	f.fx("bolt",from,v.pos,28,NATURE,0.31)
	f.hit(v,power,"弱化能流")
	f.buff(v,"弱化能流",10,{"dmg":-(8+6*n)*(1.0 if v.player else 0.5)})
	seen.append(v)
	var next: Dictionary = f.nearest(v.pos,1,465,seen)
	if not next.is_empty():
		f.after(0.25,func(g): relay(g,v.pos,next,n,power*0.96,seen))


static func orbit(f,d:Dictionary,n:int) -> void:
	if not is_same(f.state.get("orbit"),d): return
	var t: float = f.clock - d.start
	d.r = clampf(d.r+d.mode*250.0/30,100,875)
	d.a += TAU/30/(1.5+0.15*(5-d.spent.size()))
	var finish: bool = t>=19-f.EPS or not f.alive(f.hero)
	for i in 5:
		if i>t+f.EPS or i in d.spent: continue
		var p: Vector2 = f.hero.pos+Vector2.from_angle(d.a+i*TAU/5)*d.r
		f.fx("ring",p,p,30,ICE,0.085)
		var boom := finish
		for u in f.around(p,175):
			if f.has(u,"魔免"): continue
			if u.player:
				if u.pos.distance_to(p)<=95: boom = true
			elif u not in d.touch[i]:
				d.touch[i].append(u)
				f.hit(u,2+6*n,"幽魂接触")
		if boom:
			d.spent.append(i)
			f.area(p,325,25*n,"幽魂爆炸",0,0,ICE)
	if finish or d.spent.size()==5:
		f.state.erase("orbit")
		f.refresh_commands()
	else:
		f.after(1.0/30,func(g): orbit(g,d,n))


func commands(f,s: Array) -> void:
	match f.code:
		"O01F":
			setup(s,"assg",[
				"联结友军，双方移速增加 17%，分享生命和魔法回复。减速穿过连线的敌人。",
				"召出 5 个旋转的幽魂。接触敌方英雄时爆炸，用 D、F 调节半径。",
				"持续消耗当前生命和魔法，换取攻速和减伤。联结目标共享。",
				"延迟传送自己和联结队友。12 秒后返回原地。"])
		"E02X":
			setup(s,"uusu",[
				"举起敌人，再按同一键指定落点。落地时眩晕附近其他敌人。",
				"每次弹射损失 4% 伤害，降低敌人攻击力 10 秒。",
				"提高 900 范围内友军的魔法抗性。",
				"先按 F3 让靶子施法，再窃取它最近释放的技能。神杖缩短冷却并提高射程。"])
	if f.code=="O01F":
		if f.state.has("tether"): switch_command(s[0],"release","断开联结","self","立即断开与队友的联结。")
		if f.state.has("orbit"):
			f.extra("A24A","幽魂收拢","D",f.ranks[1],0,0)
			f.extra("A24B","幽魂扩散","F",f.ranks[1],0,0)
			for i in [4,5]:
				s[i].target = "self"
				s[i].tip = "每秒改变半径 250。再次按下停留在当前半径。"
	else:
		if f.state.has("lift"):
			switch_command(s[0],"A27X","选择落点","ground","选择投掷方向。最远移动 375。")
		if f.scepter:
			s[3].cd = 2
			s[3].reach = 1400
		if f.copied:
			var source: Array = f.copied.casts
			var indices := [f.state.index]
			for i in range(4,source.size()):
				if source[i].rank>0: indices.append(i)
			for i in indices.slice(0,2):
				var spell: Dictionary = source[i].duplicate()
				spell.key = "D" if s.size()==4 else "F"
				spell.slot = -1
				spell.stolen = i
				spell.point = minf(0.1,spell.point)
				spell.tip = "窃取 · "+spell.tip
				s.append(spell)

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A1TA":
			f.state.tether = {"ally":v,"hp":h.hp,"mp":h.mp,"end":f.clock+12,
				"pull":h.pos.distance_to(v.pos)>700,"slowed":[]}
			for u in [h,v]: f.buff(u,name,99999,{"move":0.17})
		"release": untether(f)
		"A1T8":
			f.state.orbit = {"start":f.clock,"spent":[],"r":150.0,"a":0.0,"mode":0,
				"touch":[[],[],[],[],[]]}
			orbit(f,f.state.orbit,n)
		"A24A","A24B":
			var mode := -1 if o.id=="A24A" else 1
			f.state.orbit.mode = 0 if f.state.orbit.mode==mode else mode
		"A28Q": on_off(f,name,{"ias":30+10*n,"taken":-0.05*n})
		"A1TB":
			var delay := 2.75-0.25*n
			f.fx("warn",p,p,180,ICE,delay)
			f.after(delay,func(g):
				if not g.alive(h) or g.disabled(h) or g.has(h,"沉默"): return
				var home: Vector2 = h.pos
				ferry(g,p)
				g.buff(h,name,12)
				g.after(12,func(b):
					if b.alive(h): ferry(b,home)
				)
			)
		"A27F":
			var secs := 1.25+0.25*n
			f.disable(v,secs)
			var lift := {"to":v.pos,"u":v}
			f.state.lift = lift
			f.buff(v,name,secs)
			f.fx("zone",v.pos,v.pos,120,NATURE,secs)
			f.after(secs-0.5,func(g):
				g.state.erase("lift")
				g.refresh_commands()
				shift(g,v,lift.to,0.5)
				g.after(0.5,func(b):
					b.fx("ring",v.pos,v.pos,350,NATURE)
					for u in b.around(v.pos,350):
						if u!=v: b.disable(u,0.75+n*0.25)
				)
			)
		"A27X":
			var lift: Dictionary = f.state.lift
			lift.to = lift.u.pos.move_toward(p,375)
			f.fx("warn",lift.to,lift.to,350,NATURE,0.6)
		"A27G": relay(f,h.pos,v,n,n*70,[])
		"A27H":
			var record: Dictionary = f.state.stealable
			projectile(f,v.pos,h,900,NATURE,func(g,_u): borrow(g,record,n))


static func ferry(f,p:Vector2) -> void:
	var delta: Vector2 = p-f.hero.pos
	f.fx("ring",f.hero.pos,f.hero.pos,145,ICE)
	f.hero.pos = p
	if f.state.has("tether"): f.state.tether.ally.pos += delta
	f.fx("ring",p,p,145,ICE)
