extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	pulse(f)


func allow(f,o: Dictionary) -> bool:
	if o.id=="A01V":
		var tree := tree_near(f,o.point,350)
		if not tree.is_finite(): return f.fail("请选择树木附近")
		if tree in f.state.eyes: return f.fail("这棵树已放置丛林之眼")
		o.point = tree
	if o.id=="A01Z" and not tree_near(f,o.victim.pos,375).is_finite(): return f.fail("需要靠近树木")
	if o.id=="A0I3" and o.victim==f.hero: return f.fail("请选择其他单位")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h): return
	var n: int = f.ranks[2]
	match f.code:
		"Hamg":
			for u in f.around(h.pos,99999,0):
				if f.has(u,"隐身") and not tree_near(f,u.pos,375).is_finite(): u.buffs.erase("隐身")
		"Harf":
			if n:
				for u in f.around(h.pos,350): slow(f,u,"退化光环",0.3,0.02+0.08*n,2+8*n)
		"Udea":
			if f.ranks[3] and h.hp<400 and not f.remaining("A0NS"): borrowed(f)
		"E01A":
			if f.has(h,"巫毒恢复术") and f.ticks%20<6:
				n = f.ranks[1]
				var cost := (4+4*n)/3.0
				if h.mp<cost:
					h.buffs.erase("巫毒恢复术")
					f.refresh_commands()
					return
				drain(h,cost)
				for u in f.around(h.pos,500,0): f.heal(u,2*cost)
		"U00E":
			if f.ranks[1] and f.ticks>0 and f.ticks%60==0:
				for u in f.around(h.pos,1200):
					f.hit(u,u.max_hp*0.003*(1+f.ranks[1]),"竭心光环",3)


static func borrowed(f) -> void:
	var n: int = f.ranks[3]
	purge(f.hero)
	f.buff(f.hero,"回光返照",3+n+int(f.scepter))
	f.cooldowns.A0NS = f.clock+70-10*n
	f.note("回光返照 · 伤害转为治疗",NATURE)


static func burst_shield(f,u:Dictionary) -> void:
	if not u.has("shield"): return
	u.erase("shield")
	u.buffs.erase("无光之盾")
	f.area(u.pos,675,80+30*f.ranks[1],"无光之盾",0,0,DARK)


static func healing(f,tag:String,v:Dictionary,n:int,time:int) -> void:
	f.buff(v,tag,time)
	f.every(time,1,func(g):
		if not v.buffs.has(tag): return
		match tag:
			"活体护甲": g.heal(v,1+3*n)
			"极寒之拥": g.heal(v,20+(0.02+0.01*n)*v.max_hp)
			"守护天使": g.heal(v,25)
			"涤罪之焰": g.heal(v,11*n)
	)


static func cask(f,from:Vector2,v:Dictionary,n:int,left:int) -> void:
	projectile(f,from,v,1000,GOLD,func(g,u):
		g.hit(u,50 if u.player else 50+25*n,"麻痹药剂")
		g.disable(u,1 if u.player else 5)
		if left==0: return
		var next: Dictionary = g.nearest(u.pos,1,575,[u])
		if not next.is_empty(): g.after(0.1,func(b): cask(b,u.pos,next,n,left-1))
	)


static func wake(f) -> void:
	for u in f.units:
		if u.has("dream"):
			u.buffs.erase("睡眠")
			u.erase("dream")
	f.state.erase("dream")
	f.refresh_commands()


static func dream(f,v:Dictionary,duration:float) -> void:
	if not f.alive(v) or f.has(v,"魔免"): return
	f.state.dream = v
	var ends: float = f.clock+duration
	v.dream = ends
	f.disable(v,duration,"睡眠")
	f.every(floori(duration),1,func(g):
		if v.get("dream",-1)==ends: g.hit(v,20,"噩梦",3)
	)
	f.after(duration,func(g):
		if v.get("dream",-1)==ends: wake(g)
	)
	f.refresh_commands()


static func dispel(v:Dictionary) -> void:
	for tag in v.buffs.keys():
		var mods: Dictionary = v.buffs[tag].mods
		if tag in ["涤罪之焰","命运敕令","魔免","隐身","缴械"] or mods.get("move",0)>0 or mods.get("ias",0)>0:
			v.buffs.erase(tag)


static func fortune(f,v:Dictionary,n:int) -> void:
	var token: int = f.state.get("channel_number",0)+1
	f.state.channel_number = token
	f.state.channel_until = f.clock+3
	var start_time: float = f.clock
	var sent := [false]
	f.every(60,0.05,func(g):
		if sent[0] or not g.alive(g.hero): return
		if g.state.channel_number==token and g.clock-start_time<2.999: return
		sent[0] = true
		var time := maxf(0.5,g.clock-start_time)
		projectile(g,g.hero.pos,v,1000,ICE,func(b,t):
			b.fx("ring",t.pos,t.pos,215,ICE)
			for enemy in b.around(t.pos,215):
				if b.has(enemy,"魔免"): continue
				dispel(enemy)
				b.hit(enemy,75*n,"气运之末")
				b.disable(enemy,time,"缠绕")
		)
	)


static func promise(f,v:Dictionary,time:float) -> void:
	purge(v)
	f.buff(v,"虚妄诺言",time)
	f.buff(v,"隐身",time)
	v.delayed_life = {"damage":0.0,"heal":0.0}
	f.after(time,func(g):
		var change: float = 2*v.delayed_life.heal-v.delayed_life.damage
		v.erase("delayed_life")
		g.note("虚妄诺言 · 净生命变化 %+.2f" % change,DARK)
		if change>=0: g.heal(v,change)
		else: g.hit(v,-change,"虚妄诺言",3)
	)



func commands(f,s: Array) -> void:
	match f.code:
		"Hamg":
			setup(s,"auas",[
				"友军在树旁隐身并加速 10%，离树超过 375 则解除。",
				"寄生 4.5 秒，减速 28%，六次吸血并治疗附近友军。",
				"吸收 4 至 7 次伤害并回复生命，最多 15 秒。",
				"范围缠绕并缴械。神杖可用丛林之眼，让树旁敌人额外持续受伤。"])
		"Harf":
			setup(s,"abss",[
				"治疗友军，并对其附近敌人造成等额纯粹伤害。",
				"驱散目标并给予魔免 6 至 12 秒。也可指定敌方。",
				"降低 350 内敌人的攻速和移速。",
				"附近友军获得 1000 护甲和生命回复。神杖全图生效并延长。"])
		"Udea":
			setup(s,"bass",[
				"牺牲自己的生命，治疗友军或伤害敌人。",
				"驱散并吸收最多 200 伤害。盾破时对附近造成同量伤害。",
				"普攻减速，打击被标记的敌人可提高攻速和移速。",
				"解除控制并将伤害转为治疗。生命低于 400 时自动触发，神杖分担友军伤害。"])
		"N01W":
			setup(s,"uaag",[
				"减速逐秒增强，三秒后再持续造成七次物理伤害。",
				"5 秒内生命不会低于 1。",
				"弹跳治疗友军，每位被治疗者周围分别结算物理伤害。",
				"持续 24 秒改变范围内英雄护甲，友军增加、敌军减少。"])
		"E01A":
			setup(s,"usgg",[
				"在附近敌人间反弹，对英雄晕 1 秒，对小兵晕 5 秒。",
				"持续消耗魔法，治疗 500 范围友军。再次施放关闭。",
				"诅咒 12 秒，每 4 秒按已损生命追加伤害。",
				"持续施法 8 秒，守卫自动攻击敌方英雄。神杖强化弹射与伤害。"])
		"Oshd":
			setup(s,"uubu",[
				"减少敌人 30 至 120 攻击，持续 20 秒。",
				"造成纯粹伤害并恢复自身等量生命。",
				"催眠并每秒扣除 20 生命。受到攻击时睡眠转移，可再次按键唤醒。",
				"压制目标，持续抽取魔法并造成伤害。神杖延长 2 秒，受袭者反制噩梦。"])
		"U00E":
			setup(s,"sssu",[
				"向周围释放脉冲，攻击敌人并治疗友军。",
				"每秒移除 1200 范围敌人最大生命的 0.6% 至 1.5%。",
				"击杀后恢复生命和魔法 6 秒，击杀英雄效果十倍。",
				"眩晕 1.5 秒，结束时按缺失的生命结算伤害。神杖提高系数。"])
		"N0MD":
			setup(s,"ubba",[
				"最多引导 3 秒，提前停止也能放出。落点伤害并驱散，缠绕时长随引导增加。",
				"缴械并赋予 100% 魔抗，其他伤害增加 50%。可指定敌我。",
				"先造成伤害，再持续回复生命 9 秒。可配合命运敕令救友军。",
				"驱散、隐身，延后结算伤害与治疗，结束时治疗量翻倍。"])
		"N0M7":
			setup(s,"suau",[
				"九秒内提高射程。每个目标首次中箭后减速，每秒损失当前生命的 6%。",
				"击中后向周围敌人发出冰片，初始目标不受伤害。",
				"冻结友军 4 秒，免受物理伤害且持续恢复生命。",
				"冻结目标，迫使附近敌军掉头攻击该目标。"])
	match f.code:
		"Hamg":
			if f.scepter:
				f.extra("A01V","丛林之眼","F",1,100,25,160,0.2)
				s[-1].target = "ground"
				s[-1].tip = "标记树木。疯狂生长也会作用于树旁敌人，每秒造成 175 伤害。"
		"Udea":
			s[3].free_cast = true
			s[3].point = 0
		"E01A":
			if f.has(f.hero,"巫毒恢复术"):
				s[1].cost = 0
				s[1].label = "关闭恢复术"
		"Oshd":
			if f.state.has("dream"):
				s[2].key = "3"  # T now cancels the nightmare.
				f.extra("wake","噩梦终止","T",1,0,0)
				s[-1].target = "self"
				s[-1].tip = "提前解除噩梦。"
		"U00E":
			if f.scepter:
				s[3].cost = [150,340,500][maxi(s[3].rank-1,0)]
				s[3].cd = 70

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A01Z":
			f.after(2,func(g):
				if tree_near(g,v.pos,375).is_finite(): g.buff(v,"隐身",15*n,{"move":0.10})
			)
		"A26N":
			slow(f,v,name,4.5,0.28)
			for t in [0,1,2,3,4,4.5]:
				f.after(t,func(g):
					if not g.alive(v): return
					for friend in g.around(v.pos,500,0):
						projectile(g,v.pos,friend,400,NATURE,func(b,a): b.heal(a,15*n))
					g.hit(v,15*n,name)
				)
		"A2ML":
			healing(f,name,v,n,15)
			v.layers = 3+n
		"A07Z":
			var zones: Array = f.state.eyes.duplicate()
			zones.append(h.pos)
			var time := 2.25+0.75*n
			var extra := []
			for at in zones:
				f.fx("ring",at,at,700,NATURE)
				for u in f.around(at,700):
					f.disable(u,time,"缠绕",true)
					f.disable(u,time,"缴械",true)
					if at in f.state.eyes and u not in extra:
						dot(f,u,floori(time),1,175,name)
						extra.append(u)
		"A01V":
			if p not in f.state.trees: return
			f.state.eyes.append(p)
			f.fx("ring",p,p,180,GOLD)
		"A08N":
			f.heal(v,90*n)
			f.area(v.pos,260,90*n,name,2,0,GOLD)
		"A08V":
			purge(v)
			f.buff(v,"魔免",4+2*n)
		"A0ER":
			var time := 5+n+2*int(f.scepter)
			for u in f.around(h.pos,99999 if f.scepter else 600,0):
				healing(f,name,u,n,time)
				u.buffs[name].mods.armor = 1000
		"A0I3":
			f.hit(h,25+25*n,name,2)
			projectile(f,h.pos,v,1300,DARK,func(g,u):
				if u.team==0: g.heal(u,50+50*n)
				else: g.hit(u,50+50*n,name)
			)
		"A0MF":
			purge(v)
			burst_shield(f,v)
			v.shield = 80+30*n
			var token: float = f.clock
			v.shield_at = token
			f.buff(v,name,15)
			f.after(15,func(g):
				if v.shield_at==token: burst_shield(g,v)
			)
		"A0NS": borrowed(f)
		"A2X6":
			for i in 3:
				var factor := 0.33 if n+i<4 else 0.66
				f.after(i,func(g):
					if n+i>=5: g.disable(v,1)
					else: slow(g,v,name,1,factor)
				)
			dot(f,v,7,1,8+6*n,name,1,3)
		"A10L": f.buff(v,name,5)
		"A0OR":
			var targets: Array = [v]
			if v!=h: targets.append(h)
			var next: Dictionary = f.nearest(v.pos,0,475,targets)
			while targets.size()<n+2 and not next.is_empty():
				targets.append(next)
				next = f.nearest(next.pos,0,475,targets)
			for u in targets:
				f.heal(u,60+20*n)
				f.area(u.pos,185,60+20*n,name,1,0,DARK)
		"A10Q":
			var rate := 0.5+0.25*n+0.5*int(f.scepter)
			var radius := 775 if f.scepter else 575
			f.fx("ring",p,p,radius,DARK)
			for u in heroes(f,p,radius,-1):
				for i in 24:
					f.after(i,func(g):
						g.buff(u,name,24-i,{"armor":(i+1)*rate*(1 if u.team==0 else -1)})
					)
		"A0NM": cask(f,h.pos,v,n,2*n)
		"A0NE": on_off(f,"巫毒恢复术")
		"A0NO":
			for u in heroes(f,p,180):
				if f.has(u,"魔免"): continue
				var start_hp: float = u.hp
				f.buff(u,name,12)
				for i in range(1,13):
					f.after(i,func(g):
						var extra := maxf(0,start_hp-u.hp)*(0.08+0.08*n) if i%4==0 else 0.0
						g.hit(u,5*n+extra,name)
					)
		"A0NT":
			var w := ward(f,name,p,1,0,8,700,0.22)
			hold(f,w,"无敌",8)
			channel(f,8,36,0.22,func(g):
				var targets := heroes(g,w.pos,700)
				var count := 5 if g.scepter else (2 if n==3 else 1)
				for enemy in targets.slice(0,count):
					projectile(g,w.pos,enemy,1000,DARK,func(b,t): b.hit(t,30+30*n+30*int(b.scepter),name,1,w))
			)
			f.every(80,0.1,func(g):
				if not g.has(w,"无敌") or not g.alive(h): w.hp = 0
			)
		"A2OI": f.buff(v,name,20,{"dmg":-30*n})
		"A0GK":
			if not f.has(v,"魔免"):
				f.hit(v,20+70*n,name,2)
				f.heal(h,20+70*n)
		"A04Y": dream(f,v,3+n)
		"wake": wake(f)
		"A02Q":
			var time := 7 if f.scepter else 5
			hold(f,v,"眩晕",time)
			channel(f,time,time,1,func(g):
				var gain := drain(v,v.max_mp*(0.10 if g.scepter else 0.05))
				g.heal(h,gain,true)
				g.hit(v,[100,155,215,270][n-1+int(g.scepter)],name)
			,0)
		"A05V":
			for u in f.around(h.pos,500,-1):
				projectile(f,h.pos,u,400,NATURE,func(g,t):
					if t.team==0: g.heal(t,50+20*n)
					else: g.hit(t,[75,125,200,275][n-1],name)
				)
		"A067":
			var factor: float = [0.4,0.6,0.9,1.2][n-1+int(f.scepter)]
			f.disable(v,1.5)
			f.fx("warn",v.pos,v.pos,150,NATURE,1.5)
			f.after(1.5,func(g): g.hit(v,factor*(v.max_hp-v.hp),name))
		"A2QT": fortune(f,v,n)
		"A2T5":
			if not f.has(v,"魔免"):
				f.disable(v,2+n,"缴械")
				f.buff(v,name,2+n,{"resist":1,"taken":0.5})
		"A2SG":
			var value := 90.0*n
			if v.team==0 and v.hp<value*(1-v.resist): value = maxf(0,v.hp/(1-v.resist)-10)
			f.hit(v,value,name)
			healing(f,name,v,n,9)
		"A2TF": promise(f,v,6+n)
		"A2NE":
			f.state.burnt = []
			f.buff(h,name,9,{"reach":600+100*n-h.base.reach})
		"A2LA":
			projectile(f,h.pos,v,650,ICE,func(g,t):
				for other in g.around(t.pos,500):
					if t==other: continue
					projectile(g,t.pos,other,650,ICE,func(b,u):
						b.hit(u,20+80*n,name)
						slow(b,u,name,4,0.2+0.05*n)
					)
			)
		"A2LB":
			f.disable(v,4,"冻结",true)
			healing(f,name,v,n,4)
		"A0Z0":
			var time := 2.25+0.25*n
			f.disable(v,time,"冻结",true)
			f.fx("warn",v.pos,v.pos,350,ICE,time)
			for i in ceili(20*time):
				f.after(0.05*i,func(g):
					if not g.alive(v): return
					for u in g.around(v.pos,350):
						if u==v or g.has(u,"魔免"): continue
						u.turn_on = v
						g.buff(u,"倒戈",time-0.05*i)
				)


func incoming(f,v:Dictionary,value:float,_source:Dictionary,kind:int) -> float:
	if f.has(v,"极寒之拥") and kind==1: return 0
	if f.has(v,"活体护甲"):
		v.layers -= 1
		value = maxf(0,value-20*f.ranks[2])
		if v.layers<=0: v.buffs.erase("活体护甲")
	if v.has("shield"):
		var part: float = minf(value,v.shield)
		value -= part
		v.shield -= part
		if v.shield<=0: burst_shield(f,v)
	if f.has(v,"薄葬"): value = minf(value,maxf(0,v.hp-1))
	var h: Dictionary = f.hero
	if f.has(h,"回光返照") and v.team==0:
		if v==h:
			f.heal(v,value)
			return 0
		if f.scepter and h.pos.distance_to(v.pos)<900:
			f.heal(h,value*0.35)
			return value*0.65
	return value


func hit(f,v: Dictionary,_value:float,_source:Dictionary,_kind:int,label:String) -> void:
	if v==f.hero and f.code=="Udea" and v.hp>0 and v.hp<400 and f.ranks[3] and not f.remaining("A0NS"):
		borrowed(f)
	if v.has("dream") and label!="噩梦" and label!="普攻" and label!=f.dummy.name: wake(f)


func landed(f,source: Dictionary,v: Dictionary,_amount: float) -> void:
	if f.code=="Udea" and f.ranks[2] and source.team==0:
		var n: int = f.ranks[2]
		if source==f.hero: slow(f,v,"霜之哀伤",2.5,0.05*n,5*n)
		if f.has(v,"霜之哀伤"): f.buff(source,"霜之哀伤",4.5,{"ias":10*n,"move":0.15})
	if v.has("dream"):
		var left: float = v.dream-f.clock
		wake(f)
		if left>0: dream(f,source,left)
	elif f.code=="Oshd" and v==f.hero and f.scepter and f.state.get("channel_until",0)>f.clock:
		dream(f,source,3+f.ranks[2])
	if f.code=="N0M7" and source==f.hero and f.has(source,"严寒烧灼") and v not in f.state.burnt:
		f.state.burnt.append(v)
		slow(f,v,"严寒烧灼",5,0.2+0.05*f.ranks[0])
		f.every(5,1,func(g): g.hit(v,0.06*v.hp,"严寒烧灼"))


func death(f,v: Dictionary,source:Dictionary) -> void:
	if v.has("shield"): burst_shield(f,v)
	if f.code=="U00E" and source==f.hero and v.team==1 and f.ranks[2]:
		var mult := 10 if v.player else 1
		var n: int = f.ranks[2]
		f.every(6,1,func(g):
			g.heal(source,n*mult)
			g.heal(source,(10 if n==4 else 2*n)*mult,true)
		)
