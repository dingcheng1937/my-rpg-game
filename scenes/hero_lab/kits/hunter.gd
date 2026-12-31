extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	match f.code:
		"HC92": f.state.fade = 10-2*f.ranks[1]
		"Ubal": f.state.trail = []
		"U00C":
			if creep(f,1,f.dummy.pos).is_empty(): bench_creep(f,1)
		"E002":
			if f.ranks[2]: f.buff(f.hero,"不稳定电流",99999,{"move":0.04*f.ranks[2]})
	pulse(f)


func allow(f,o:Dictionary) -> bool:
	if f.state.has("host") and o.id!="A0SX": return f.fail("先按感染键破体而出")
	if o.id=="A0SW" and (o.victim==f.hero or (o.victim.team==1 and o.victim.player)):
		var host := creep(f,1,o.point)
		if host.is_empty(): return f.fail("选择小兵或一名队友")
		o.victim = host
		o.point = host.pos
	if o.id=="A0K9" and o.victim==f.hero: return f.fail("请选择其他单位")
	if o.id=="A1DP" and not o.victim.player: return f.fail("只能连接敌方英雄")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	var n: int = f.ranks[2]
	if not f.alive(h): return
	match f.code:
		"HC92":
			if f.ranks[1] and f.clock>=f.state.fade:
				f.buff(h,"隐身",0.2,{"regen":3+f.ranks[1]})
		"Ubal":
			f.state.trail.append({"pos":h.pos,"hp":h.hp,"mp":h.mp})
			if f.state.trail.size()>51: f.state.trail.pop_front()
			if f.has(h,"隐身"):
				for u in f.around(h.pos,175):
					if u not in f.state.passed:
						f.state.passed.append(u)
						f.hit(u,50+25*f.ranks[1],"缩地")
		"Hvsh":
			if n:
				var strength := 0.0
				for u in heroes(f,h.pos,99999):
					strength += clampf((0.75-u.hp/u.max_hp)/0.6,0,1)
					if u.hp<0.3*u.max_hp: u.buffs.erase("隐身")
				if strength>0:
					f.buff(h,"嗜血渴望",0.2,{"move":0.1*n*strength,"dmg":10*n*strength,"uncapped":1})
		"H071":
			var r: int = f.ranks[3]
			if r and (f.has(h,"隐身") or f.nearest(h.pos,1,1000).is_empty()):
				if not f.state.has("unseen"): f.state.unseen = f.clock
				if f.clock>=f.state.unseen+0.5:
					f.buff(h,"暗影回复",0.2,{"move":0.25+0.05*r,"regen":(0.01+0.02*r)*h.max_hp})
			else: f.state.erase("unseen")
		"U00C":
			if f.state.has("host"):
				h.pos = f.state.host.pos
				if not f.alive(f.state.host): consume(f)
		"E01B":
			if f.state.has("trail") and f.clock<f.state.trail.until:
				var path: Dictionary = f.state.trail
				if h.pos.distance_to(Geometry2D.get_closest_point_to_segment(h.pos,path.a,path.b))<=125:
					f.buff(h,"幽鬼之刃",0.5,{"move":0.04+0.04*f.ranks[0]})


static func consume(f) -> void:
	var u: Dictionary = f.state.host
	var h: Dictionary = f.hero
	for tag in ["感染","隐身","无敌","缠绕","缴械"]: h.buffs.erase(tag)
	f.state.erase("host")
	h.pos = u.pos
	if f.alive(u) and u.team==1:
		f.heal(h,u.hp)
		f.hit(u,u.hp,"吞噬",3)
	f.area(h.pos,700,25+125*f.ranks[3],"破体而出",0,0,BLOOD)
	f.refresh_commands()


static func steal(f,v:Dictionary) -> void:
	var n: int = f.ranks[2]
	var time: int = [15,30,60,120][n-1]
	var changes := []
	for key in ["str","agi","int"]:
		if v.base[key]>1:
			attribute(v,key,-1)
			changes.append(key)
	attribute(f.hero,"agi",changes.size())
	f.buff(f.hero,"能量转移",time)
	f.buff(v,"属性流失",time)
	f.after(time,func(g):
		for key in changes: attribute(v,key,1)
		attribute(g.hero,"agi",-changes.size())
	)


static func pounce(f,direction:Vector2,index:int) -> void:
	if index>=22 or not f.alive(f.hero): return
	var h: Dictionary = f.hero
	h.pos += direction*700/22.0
	for u in heroes(f,h.pos,95):
		if f.has(u,"魔免"): continue
		u.leash = u.pos
		f.buff(u,"束缚",3.5)
		f.fx("zone",u.pos,u.pos,275,ICE,3.5)
		f.hit(u,50*f.ranks[1],"突袭")
		return
	f.after(0.03,func(g): pounce(g,direction,index+1))


static func plasma(f,n:int) -> void:
	var seen := [[],[]]
	for i in range(1,41):
		var phase := int(i>20)
		var d := mini(i,41-i)*36
		f.after(i*0.06,func(g):
			var at: Vector2 = g.hero.pos
			g.fx("zone",at,at,d,ICE,0.09)
			for u in g.around(at,d+75):
				if u in seen[phase] or u.pos.distance_to(at)<d-75: continue
				seen[phase].append(u)
				g.hit(u,(10+20*n+(80+50*n)*d/700.0)*0.5,"等离子场")
		)



func commands(f,s: Array) -> void:
	match f.code:
		"HC92":
			setup(s,"gssb",[
				"烟幕持续 6 秒，令范围内敌人沉默、减速并有几率丢失攻击。",
				"停止攻击一段时间后隐身并增加每秒回复，施法不破隐。",
				"从背面攻击附加自身敏捷 0.5 至 1.25 倍的伤害。",
				"闪到单位背后，对敌人附加伤害并攻击。每 35 秒恢复一层。"])
		"U000":
			setup(s,"guss",[
				"地刺沿直线击飞、伤害并眩晕路径上的单位。",
				"按目标智力的 3.5 至 5 倍燃烧魔法，造成等量魔法伤害。",
				"2.25 秒内，每个来源首次造成的伤害都会被反弹并使其眩晕。",
				"隐身并加速，下次攻击额外造成 250 至 550 物理伤害。"])
		"EC45":
			setup(s,"gssg",[
				"冲向指定地点，经过的敌人减速 3 秒。",
				"10% 至 25% 几率回避一次伤害。",
				"攻击有几率额外造成伤害并眩晕，在时间结界内加倍。",
				"冻结结界内除自己外的单位，神杖提高持续时间并将冷却降至 60 秒。"])
		"Ubal":
			setup(s,"gsss",[
				"释放虫群附着在沿途敌人身上，每 1.35 秒撕咬并减甲。",
				"隐身并高速移动，穿过敌人时各伤害一次。",
				"间隔 6 至 3 秒，攻击时追加一次攻击。",
				"恢复到五秒前的生命、魔法和位置，保留当前冷却。"])
		"Hvsh":
			setup(s,"bgsu",[
				"使目标造成与承受的伤害同时增加，击杀时回复 25% 最大生命。",
				"3 秒后区域内敌人受到纯粹伤害并沉默。",
				"根据敌方英雄损失的生命增加攻击和移速，低于 30% 时显形。",
				"持续 12 秒，每移动 100 距离额外损失 20 至 60 生命。"])
		"H071":
			setup(s,"sfss",[
				"延迟 1.5 秒后分十次清除控制并伤害附近敌人，自身承担一半。",
				"沿当前朝向扑出 700，限制首个敌方英雄在命中点 275 内移动。",
				"攻击英雄偷取各 1 点属性转为自身 3 点敏捷，最多持续 120 秒。",
				"隐身 4 秒并能攻击，脱离视野或隐身后获得高速回复与移速。"])
		"U00C":
			setup(s,"ssub",[
				"获得 3 至 6 秒魔免并提升攻速。",
				"每次攻击根据目标当前生命回复自身并造成等额额外伤害。",
				"目标减速 8 秒，受到的伤害可以治疗攻击者。",
				"进入目标小兵或友军。再次施放破体而出，吞噬敌兵治疗自己并波及周围。"])
		"E01B":
			setup(s,"gsss",[
				"发出幽鬼之刃，在路径上加速，命中敌人时使其减速。",
				"攻击周围没有其他敌人的目标，附加纯粹伤害。",
				"减免受到的部分伤害并向千码内敌人反射，距离越远伤害越低。",
				"每名敌方英雄身旁出现幻象，1 秒后行动。用降临换位。"])
		"E002":
			setup(s,"suss",[
				"放出等离子环，扩张和回缩各命中一次，越远伤害越高。",
				"8 秒内持续偷取目标攻击力，超过 700 距离断开，延续 18 秒。",
				"提高移速。对自己施放指向性法术的敌人将受到电击与减速。",
				"30 秒内反复打击附近生命最低的敌人并削减护甲，神杖提高频率。"])
	match f.code:
		"HC92":
			stock(f,s[3],3+s[3].rank)
			s[3].cost = 40
		"EC45":
			if f.scepter: s[3].cd = 60
		"U00C":
			if f.state.has("host"):
				s[3].id = "A0SX"
				s[3].target = "self"
				s[3].label = "破体而出"
				s[3].cost = 0
				s[3].cd = 0
				s[3].reach = 0
				s[3].point = 0
		"E01B":
			if f.state.has("ghosts"):
				f.extra("A0HA","降临","R",1,0,0,99999)
				s[-1].target = "ground"
				s[-1].tip = "选中一名鬼影的位置，与其交换。"

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A0RG":
			var radius := 225+25*n
			f.fx("zone",p,p,radius,DARK,6)
			f.every(60,0.1,func(g):
				for t in g.around(p,radius):
					if g.has(t,"魔免"): continue
					g.disable(t,0.25,"沉默")
					g.buff(t,name,0.25,{"move":-0.25,"miss":0.3+0.1*n})
			,0)
		"A0K9":
			consume_charge(f,o.skill,3+n,35)
			h.pos = v.pos-75*v.dir
			h.dir = v.dir
			if v.team==1:
				f.hit(v,10+30*n,name)
				f.after(h.base.hit*f.attack_period(h)/h.base.bat,func(g):
					if g.alive(v) and h.pos.distance_to(v.pos)<=200: orb(g,v)
				)
		"A0X7": f.line(o,750,125,20+60*n,1600,name,0,0.25+0.5*n,NATURE)
		"A1H5":
			if not f.has(v,"魔免"):
				f.blast(v,drain(v,v.base.int*(3.0+0.5*n)),name,0,0,0,DARK)
		"A2KO":
			f.state.reflected = []
			f.buff(h,name,2.25)
		"A09U": f.buff(h,"隐身",5+15*n,{"move":0.14+0.02*n})
		"A0LK":
			var time: float = o.origin.distance_to(p)/3000
			f.buff(h,"无敌",time)
			shift(f,h,p,time)
			walk_line(f,o.origin,o.dir,maxf(1,o.origin.distance_to(p)),300,3000,DARK,func(g,u,_a):
				slow(g,u,name,3,0.1+0.1*n,10+10*n)
			)
		"A0J1":
			var time := 3.5+0.5*n+int(f.scepter)
			f.fx("zone",p,p,425,DARK,time)
			for i in roundi(time*10):
				f.after(i*0.1,func(g):
					for u in g.around(p,425,-1):
						if u==h:
							g.buff(u,"时空加速",0.15,{"speed":1000,"uncapped":1})
						else:
							g.disable(u,time-i*0.1,"冻结",true)
							g.buff(u,"时间结界",time-i*0.1)
				)
		"A1QW":
			walk_line(f,h.pos,o.dir,3000,110,600,NATURE,func(g,u,_a):
				if g.has(u,name): return
				var time := 10+5*n
				g.buff(u,name,time)
				for i in ceili(time/1.35):
					g.after(i*1.35,func(b):
						if not b.has(u,name): return
						u.buffs[name].mods.armor = -1-i
						b.hit(u,12+2*n,name,1)
					)
			)
		"A0CA":
			f.buff(h,"隐身",4,{"speed":522})
			f.state.passed = []
		"A0CT":
			var snapshot: Dictionary = f.state.trail[0]
			purge(h)
			h.pos = snapshot.pos
			h.hp = snapshot.hp
			h.mp = snapshot.mp
			f.fx("wave",p,h.pos,150,ICE,0.3)
		"A311": f.buff(v,name,8+n,{"outgoing":0.20+n*0.05,"taken":0.20+n*0.05})
		"A2X9":
			f.fx("warn",p,p,600,BLOOD,3)
			f.after(3,func(g):
				for u in g.around(p,600):
					if not g.has(u,"魔免"):
						g.hit(u,80+40*n,name,2)
						g.disable(u,2+n,"沉默")
			)
		"A0LH":
			f.buff(v,name,12)
			var last := [v.pos]
			f.every(48,0.25,func(g):
				var distance: float = v.pos.distance_to(last[0])
				last[0] = v.pos
				if distance<=1300: g.hit(v,distance*0.2*n,name,2)
			)
		"A1IM":
			f.fx("warn",h.pos,h.pos,325,DARK,1.5)
			f.every(10,0.1,func(g):
				if not g.alive(h): return
				purge(h)
				g.area(h.pos,325,7.5*n,name,0,0,DARK)
				g.hit(h,3.75*n,name)
			,1.5)
		"A1J7": pounce(f,o.dir,0)
		"A1IN": f.buff(h,"隐身",4)
		"A2TT":
			purge(h)
			f.buff(h,"魔免",2+n,{"ias":[30,45,60,80][n-1]})
		"A194":
			f.buff(v,name,8)
			for i in 8:
				f.after(i,func(g):
					slow(g,v,"伤口减速",1,[0.7,0.7,0.6,0.5,0.3,0.1,0.1,0.1][i])
				)
		"A0SW":
			f.state.host = v
			h.pos = v.pos
			for tag in ["感染","隐身","无敌","缠绕","缴械"]: f.buff(h,tag,99999)
		"A0SX": consume(f)
		"A0HW":
			var end: Vector2 = h.pos+o.dir*2000
			f.state.trail = {"a":h.pos,"b":end,"until":f.clock+12}
			f.fx("strip",h.pos,end,110,DARK,12)
			walk_line(f,h.pos,o.dir,2000,125,800,DARK,func(g,u,_a):
				g.hit(u,50*n,name)
				slow(g,u,name,7,0.04+0.04*n)
			)
		"A0H9":
			f.state.ghosts = []
			for foe in heroes(f,h.pos,99999):
				var ghost := clone(f,"鬼影",foe.pos-foe.dir*90,3+n,0.4,2)
				ghost.auto = false
				ghost.hunt = foe
				f.after(1,func(_g): ghost.auto = true)
				f.state.ghosts.append(ghost)
			f.after(3+n,func(g):
				g.state.erase("ghosts")
				g.refresh_commands()
			)
		"A0HA":
			var best := INF
			var chosen := {}
			for ghost in f.state.ghosts:
				if f.alive(ghost) and ghost.pos.distance_to(p)<best:
					chosen = ghost
					best = ghost.pos.distance_to(p)
			if not chosen.is_empty():
				var old: Vector2 = h.pos
				h.pos = chosen.pos
				chosen.pos = old
				f.fx("bolt",old,h.pos,25,DARK)
		"A1E7": plasma(f,n)
		"A1DP":
			var link := [true]
			for i in range(1,161):
				f.after(i*0.05,func(g):
					if not link[0]: return
					if not g.alive(h) or not g.alive(v) or h.pos.distance_to(v.pos)>700:
						link[0] = false
						return
					if i%4==0: g.fx("bolt",h.pos,v.pos,10,ICE,0.15)
					if i%20==0:
						var bonus := 7*n*int(i/20)
						g.buff(h,name,18,{"dmg":bonus})
						g.buff(v,name,18,{"dmg":-bonus})
				)
		"A1AO":
			var interval := 0.8-0.1*n-(0.15 if f.scepter else 0.0)
			f.buff(h,name,30)
			f.every(ceili(30/interval),interval,func(g):
				if not g.alive(h): return
				var enemies: Array = g.around(h.pos,500)
				if enemies.is_empty(): return
				enemies.sort_custom(func(a,b): return a.hp<b.hp)
				var u: Dictionary = enemies[0]
				g.buff(u,"风暴减甲",30,{"armor":g.stat(u,"armor_loss")-1,"armor_loss":g.stat(u,"armor_loss")-1})
				g.fx("bolt",h.pos,u.pos,20,ICE)
				g.after(0.3,func(b): b.hit(u,25+12.5*n,name,1))
			,0)


func attack(f,source:Dictionary,v:Dictionary,value:float) -> float:
	if source!=f.hero: return value
	var n: int = f.ranks[2]
	match f.code:
		"HC92":
			f.state.fade = f.clock+10-2*f.ranks[1]
			source.buffs.erase("隐身")
			if n and v.dir.dot(v.pos.direction_to(source.pos))<-0.5:
				value += source.base.agi*(0.25+0.25*n)
				f.floating(source,"背刺",BLOOD)
		"U000":
			if f.has(source,"隐身"):
				source.buffs.erase("隐身")
				value += 100+150*f.ranks[3]
		"Ubal": source.buffs.erase("隐身")
		"U00C":
			if f.ranks[1]:
				var extra: float = v.hp*(0.03+0.01*f.ranks[1])
				f.heal(source,extra)
				value += extra
	return value


func landed(f,source:Dictionary,v:Dictionary,_amount:float) -> void:
	var n: int = f.ranks[2]
	if f.code=="E01B" and source.team==0 and f.ranks[1]:
		if f.around(v.pos,325).size()==1: f.hit(v,5+15*f.ranks[1],"荒芜",2,source)
	if source!=f.hero or not n: return
	match f.code:
		"EC45":
			roll_stun(f,v,5+5*n,(30+10*n)*(2 if f.has(v,"时间结界") else 1),1,"时间锁定",0)
		"Ubal":
			if f.remaining("A0CG")==0:
				f.cooldowns.A0CG = f.clock+7-n
				f.after(0.25,func(g): g.strike(source,v,0,false))
		"H071":
			if v.player and f.alive(v): steal(f,v)


func incoming(f,v:Dictionary,value:float,source:Dictionary,kind:int) -> float:
	if f.code=="Hvsh" and source!=v:
		value *= 1+f.stat(source,"outgoing")
	if v!=f.hero or source.team==0: return value
	match f.code:
		"U000":
			if f.has(v,"尖刺外壳") and source not in f.state.reflected:
				f.state.reflected.append(source)
				f.hit(source,value,"尖刺外壳",kind)
				f.disable(source,0.6*f.ranks[2])
				return 0.0
		"EC45":
			if f.ranks[1] and roll(f,5+5*f.ranks[1]):
				f.floating(v,"回到过去",DARK)
				return 0.0
		"E01B":
			if f.ranks[2]:
				var part: float = value*(0.06+0.04*f.ranks[2])
				for u in f.around(v.pos,1000):
					f.hit(u,part*minf(1.0,(1000-u.pos.distance_to(v.pos))/700.0),"折射",2)
				return value-part
	return value


func hit(f,v:Dictionary,value:float,source:Dictionary,_kind:int,_label:String) -> void:
	if f.has(v,"撕裂伤口") and source.team!=v.team:
		f.heal(source,value*(0.10+0.05*f.ranks[2]))


func enemy_spell(f,caster:Dictionary,_cost:float) -> void:
	var n: int = f.ranks[2]
	if f.code=="E002" and n and f.state.foe_last.target==f.hero and f.state.foe_last.skill.target=="unit":
		f.hit(caster,10+30*n,"不稳定电流")
		slow(f,caster,"不稳定电流",0.3*n,1)


func death(f,v:Dictionary,source:Dictionary) -> void:
	if f.code=="Hvsh" and (f.has(v,"血之狂暴") or f.has(source,"血之狂暴")):
		f.heal(source,v.max_hp*0.25)
