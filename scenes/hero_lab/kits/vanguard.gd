extends "res://scenes/hero_lab/kits/kit.gd"


func start(f) -> void:
	if f.code=="U00F" and f.ranks[2]:
		f.buff(f.hero,"腐肉堆积",99999,{"resist":0.75*(0.04+0.02*f.ranks[2])})


func commands(f,s: Array) -> void:
	match f.code:
		"Opgh":
			setup(s,"susu",[
				"强迫 300 内敌人攻击自己，获得 40 护甲，持续 2 至 3.2 秒。",
				"每秒持续伤害 10 秒，目标击杀单位后解除。偷取 12% 移速。",
				"每次受到攻击都有机会伤害 300 内敌人。打开靶反击或用怒吼测试。",
				"生命不高于 %d 时直接斩杀，刷新冷却并为友军加速。" % (([300,425,550] if f.scepter else [250,325,400])[maxi(0,s[3].rank-1)])])
			if f.scepter: s[3].cd = 6
		"U00F":
			setup(s,"gssu",[
				"发射钩子，拉回路径上第一个碰到的单位。只对敌方造成纯粹伤害。",
				"开关技能。每 0.2 秒伤害自己和身边敌人，减缓敌人移速。",
				"被动提高魔抗。附近 475 内敌方英雄死亡时额外增加力量。",
				"持续施法咬住敌人。英雄持续 3 秒，普通单位 6 秒。神杖增加力量伤害并治疗。"])
			s[1].point = 0
		"H000":
			setup(s,"suss",[
				"半径 315，践踏造成 100 至 250 点伤害和 2 至 2.75 秒眩晕。",
				"近身伤害自己和目标周围的敌人。反伤不能致死。",
				"敌人对自己发动攻击时，按力量反弹物理伤害。",
				"全体友军极速奔跑 3.75 秒。每个敌人只能受到一次冲撞和 1.5 秒减速。"])
		"H001":
			setup(s,"usss",[
				"飞锤追踪目标，命中时对 255 范围造成伤害和 2 秒眩晕。",
				"普攻对目标附近其他敌人溅射 20% 至 65% 伤害。",
				"900 内友军获得 12% 移速和 4 至 16 点护甲，持续 8 秒。",
				"提升基础攻击力 100% 至 200%，持续 25 秒。神杖让友方英雄获得一半加成。"])


func cast(f,o: Dictionary) -> void:
	var n: int = o.rank
	var v: Dictionary = o.victim
	var h: Dictionary = f.hero
	var name: String = o.name
	match o.id:
		"A0I6":
			var time := 1.6+n*0.4
			f.fx("ring",h.pos,h.pos,300,BLOOD)
			f.buff(h,name,time,{"armor":40})
			for u in f.around(h.pos,300): f.disable(u,time,"嘲讽",true)
		"A0S1":
			if f.has(v,"魔免"): return
			v.hunger = f.clock
			var stamp: float = f.clock
			slow(f,v,name,10,0.12)
			f.buff(h,name+str(f.units.find(v)),10,{"move":0.12})
			f.every(10,1.0,func(g):
				if v.hunger == stamp: g.hit(v,8+8*n,name)
			)
		"A0E2":
			var threshold: float = ([300,425,550] if f.scepter else [250,325,400])[n-1]
			f.fx("slash",h.pos,v.pos,80,BLOOD)
			if v.hp<=threshold:
				f.hit(v,v.hp,name,3)
				if not f.alive(v):
					reset_cooldown(f,o.id)
					for a in f.around(h.pos,900,0): f.buff(a,"淘汰",10 if f.scepter else 6,{"move":0.4,"ias":40})
			else: f.hit(v,[150,250,300][n-1],name)
		"A06I":
			walk_line(f,o.origin,o.dir,800+100*n,125,50.0/0.0375,BLOOD,func(g,u,at):
				var travel: float = o.origin.distance_to(at)*0.03/50.0
				var end: Vector2 = o.origin+o.dir*70
				g.fx("wave",u.pos,end,28,BLOOD,travel)
				if u.team==1:
					g.hit(u,90*n,name,2)
					g.disable(u,travel,"眩晕",true)
				shift(g,u,end,travel)
			,true,-1)
		"A06K": on_off(f,name)
		"A0FL":
			var secs := 3 if v.player else 6
			hold(f,v,"眩晕",secs)
			channel(f,secs,secs,1,func(g):
				if not g.alive(v): return
				var damage: float = 25+50*n+(h.base.str if g.scepter else 0)
				var dealt: float = g.hit(v,damage,name)
				if g.scepter: g.heal(h,dealt)
			,0)
		"A00S": f.area(h.pos,315,50+50*n,name,0,1.75+0.25*n,GOLD)
		"A2ON":
			var power := 100+75*n
			f.area(v.pos,190,power,name,0,0,BLOOD)
			f.hit(h,minf(power,(h.hp-1)/(1.0-h.resist)),name)
		"A2O6":
			f.state.trampled = []
			for a in f.around(h.pos,99999,0): f.buff(a,name,3.75,{"speed":522})
			f.every(75,0.05,func(g):
				for a in g.around(h.pos,99999,0):
					if not g.has(a,name): continue
					for u in g.around(a.pos,130):
						if u in g.state.trampled: continue
						g.state.trampled.append(u)
						g.hit(u,h.base.str*n,name)
						slow(g,u,name,1.5,1)
			,0)
		"A190":
			var travel: float = h.pos.distance_to(v.pos)/1000
			f.fx("shot",h.pos,v.pos,35,ICE,travel)
			f.after(travel,func(g): g.area(v.pos,255,25+75*n,name,0,2,ICE))
		"A2IS":
			f.fx("ring",h.pos,h.pos,900,GOLD)
			for a in f.around(h.pos,900,0): f.buff(a,name,8,{"move":0.12,"armor":4*n})
		"A1WH":
			f.buff(h,name,25,{"attack":0.5+0.5*n})
			if f.scepter:
				for a in f.around(h.pos,900,0):
					if a.player and a!=h: f.buff(a,name,25,{"attack":0.25+0.25*n})


func pulse(f) -> void:
	if f.code=="U00F" and f.ticks%12==0 and f.alive(f.hero) and f.has(f.hero,"腐烂"):
		var amt: int = 2+5*f.ranks[1]
		f.fx("ring",f.hero.pos,f.hero.pos,250,NATURE,0.25)
		for v in f.around(f.hero.pos,250):
			slow(f,v,"腐烂",0.4,0.27)
			f.hit(v,amt,"腐烂")
		f.hit(f.hero,amt,"腐烂")


func attack(f,source: Dictionary,v: Dictionary,value: float) -> float:
	var n: int = f.ranks[2]
	if v==f.hero and n>0:
		if f.code=="Opgh" and f.state.get("next_spin",0.0)<=f.clock:
			f.state.attempts = f.state.get("attempts",0)+1
			if roll(f,f.state.attempts*5.570):
				f.state.attempts = 0
				f.state.next_spin = f.clock+0.5-0.05*n
				f.area(v.pos,300,65+35*n,"反击螺旋",1,0,BLOOD)
		if f.code=="H000":
			f.hit(source,14+2*n+(0.18+0.08*n)*v.base.str,"反击",1)
	if f.code=="H001" and source==f.hero and f.ranks[1]:
		for u in f.around(v.pos,300):
			if u!=v: f.hit(u,value*(0.05+0.15*f.ranks[1]),"巨力挥舞",2)
	return value


func death(f,v: Dictionary,source: Dictionary) -> void:
	if f.code=="U00F" and v.player and v.team==1 and v.pos.distance_to(f.hero.pos)<=475:
		var old: int = f.state.get("heap",0)
		f.state.heap = old+1
		var gain: float = 0.5+0.5*f.ranks[2] if f.ranks[2]>0 else 0.0
		attribute(f.hero,"str",floori((old+1)*gain)-floori(old*gain))
	if f.code=="Opgh":
		for u in [source,v]:
			if u.has("hunger"):
				u.hunger = -1.0
				u.buffs.erase("战斗饥渴")
				f.hero.buffs.erase("战斗饥渴"+str(f.units.find(u)))
