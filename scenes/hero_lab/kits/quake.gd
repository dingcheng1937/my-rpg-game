extends "res://scenes/hero_lab/kits/kit.gd"


func start(f) -> void:
	if f.code=="Ucrl":
		var n: int = f.ranks[2]
		var ult: int = f.ranks[3]
		if n: f.buff(f.hero,"崎岖外表",99999,{"armor":1+n})
		if ult: f.buff(f.hero,"长大！",99999,{"dmg":50*ult,"speed":20*ult,"ias":-5-15*ult,"reach":107 if f.scepter else 0})
	pulse(f)


func allow(f,o: Dictionary) -> bool:
	if o.id=="A0BZ" and f.around(f.hero.pos,275,-1).size()<2: return f.fail("附近没有可投掷的单位")
	return true


func pulse(f) -> void:
	if f.code=="O015" and f.ranks[2]>0 and f.alive(f.hero):
		var factor: float = 0.2+0.2*f.ranks[2]
		var spirit: Dictionary = f.state.get("spirit",{})
		for v in f.around(f.hero.pos,275):
			f.buff(v,"自然秩序",0.25,{"armor":-v.armor*factor})
		var where: Vector2 = spirit.pos if f.alive(spirit) else f.hero.pos
		for u in f.around(where,275):
			f.buff(u,"削弱魔抗",0.25,{"resist":-u.resist*factor})


static func return_to_mark(f) -> void:
	var m: Dictionary = f.state.get("mark",{})
	if m.is_empty(): return
	if f.alive(m.target) and not f.has(m.target,"魔免"):
		f.fx("bolt",m.target.pos,m.at,26,ICE)
		m.target.pos = m.at
	f.state.erase("mark")
	f.refresh_commands()


static func recall(f) -> void:
	var spirit: Dictionary = f.state.get("spirit",{})
	if not f.alive(spirit): return
	spirit.hp = 0
	var n: int = f.ranks[1]
	f.buff(f.hero,"先祖之魂",9,{"dmg":n*spirit.power,"move":spirit.haste})
	f.state.erase("spirit")
	f.refresh_commands()


func commands(f,s: Array) -> void:
	match f.code:
		"Otch":
			setup(s,"gsss",[
				"沿前方裂开一道沟壑，伤害并眩晕沿线单位，持续阻挡移动。",
				"下一次普攻额外造成 100% 至 400% 攻击伤害，持续 14 秒。",
				"施放技能时对自身 300 范围造成伤害和眩晕。",
				"每个附近敌人都产生一道回波，神杖令英雄产生第二道回波。"])
		"Ucrl":
			setup(s,"guss",[
				"落石连续打击目标区域，被投掷的单位受到额外伤害。",
				"抓取附近 275 以内的单位，扔向指定敌人。",
				"提高护甲。近身攻击自己的敌人有概率受到反击与眩晕。",
				"增加基础攻击与移速，减少攻速，增强投掷。神杖增加攻击范围。"])
		"Ofar":
			setup(s,"usss",[
				"巨浪伤害目标，减速 40%，降低 2 至 5 护甲，持续 4 秒。",
				"格挡普攻，六秒内累计受伤达到阈值时清除负面状态。",
				"在 400 内挥锚，造成物理伤害，削减攻击力 6 秒。",
				"触手向四周扩散，伤害并眩晕范围内的敌人。"])
		"U00K":
			setup(s,"gsss",[
				"钻地到指定地点，沿路刺穿和眩晕敌人。",
				"持续施法，沙尘内隐身并每秒造成伤害。移动或施法打断。",
				"普攻染毒 8 秒，目标死亡时爆炸，波及 400 以内。",
				"引导 2 秒后产生 6 至 10 次地震，每次 110 伤害。神杖额外震两次。"])
		"UC11":
			setup(s,"gags",[
				"沿直线释放一次震荡波，造成 75 至 300 魔法伤害。",
				"提高友军攻击力并赋予近战溅射，持续 40 秒。",
				"向落点冲锋，拖走路上敌人，落地减速并受伤。",
				"将附近敌人拉到身前，穿透魔免眩晕，并造成伤害。"])
		"H06S":
			setup(s,"gsug",[
				"标记地点，2 秒后喷发并击飞目标，落地后减速。",
				"下次攻击附加伤害并大范围溅射，内置冷却随等级缩短。",
				"标记敌人 4 秒，可提前按返回，把敌人拉回标记地点。",
				"沿指定方向行驶后撞击，船上的朗姆酒让友军延后承受部分伤害。"])
		"O015":
			setup(s,"sgsg",[
				"蓄力 1.4 秒，本体与先祖之魂分别重踏，受到伤害会醒来。",
				"放出先祖之魂，返回时按命中单位数提升移速和攻击力。",
				"降低附近敌方的基础护甲与基础魔抗，最高 100%。",
				"三秒后地裂合拢，按最大生命的 35% 造成物理和魔法各半伤害。"])
		"UC91":
			setup(s,"sssu",[
				"提升移速 16 秒，期间受到的伤害增加 15%。",
				"375 范围物理伤害、眩晕，结束后减速。",
				"普攻有 10% 至 25% 几率造成额外伤害并眩晕 1 秒。",
				"显形并降低目标 10、15、20 护甲，持续 25 秒。"])
	if f.code=="Otch":
		s[3].point = 0
		if s[3].rank==3: s[3].tip = "此版原图在三级首放没有初始伤害，每个单位发出 70 伤害回波。"
	if f.code=="U00K" and f.scepter: s[3].cd -= 20
	if f.code=="H06S" and f.state.has("mark"):
		f.extra("return","返回","X",1,0,0)
		s[-1].target = "self"
		s[2].key = "3"  # X now returns the marked target.
	if f.code=="O015" and f.state.has("spirit"):
		f.extra("recall","召回先祖","R",1,0,0)
		s[-1].target = "self"

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	if f.code=="Otch" and f.ranks[2]:
		var lv: int = f.ranks[2]
		f.area(h.pos,300,25+25*lv,"余震",0,0.3+0.3*lv,GOLD)
	match o.id:
		"A0SK":
			var length := 1440
			f.fx("wave",h.pos,h.pos+o.dir*length,160,GOLD,0.35)
			var origin: Vector2 = h.pos+o.dir*100
			f.state.wall = {"a":origin,"b":o.origin+o.dir*length,"expires":f.clock+8}
			for i in 24:
				var at: Vector2 = h.pos+o.dir*60*(i+1)
				f.fx("ring",at,at,55,GOLD,8)
			for u in f.around(h.pos,1690):
				var proj: float = clampf((u.pos-o.origin).dot(o.dir),60,length)
				if u.pos.distance_to(o.origin+proj*o.dir)<=250:
					f.hit(u,75+50*n,name)
					f.disable(u,0.75+0.25*n)
		"A0DL": f.buff(h,name,14,{"attack":n})
		"A0DH":
			var pool: Array = f.around(h.pos,600)
			var echoes := []
			for u in pool:
				echoes.append(u.pos)
				if f.scepter and u.player: echoes.append(u.pos)
			# EchoSlam_OnSpellEffect has two level-two branches in this Open map.
			# A fresh level-three single-target cast therefore emits only its echo.
			var initial: float = [160,210,0][n-1]
			f.area(h.pos,600,initial,name,0,0,GOLD)
			for center in echoes:
				f.after(0.1,func(g): g.area(center,575,25+15*n,"回波",0,0,GOLD))
		"A0LL":
			var amount: float = [25,45,65,75][n-1]
			f.fx("warn",p,p,275,GOLD,0.25)
			f.every(8,0.25,func(g):
				g.fx("ring",p,p,275,GOLD,0.25)
				for u in g.around(p,275):
					g.hit(u,amount*0.5,name)
					if g.has(u,"投掷"): g.hit(u,amount,"投掷追伤")
					g.disable(u,0.25)
			)
		"A0BZ":
			var pool: Array = f.around(h.pos,275,-1)
			pool.erase(h)
			var body := random_unit(f,pool)
			f.buff(body,"投掷",1)
			f.disable(body,1)
			shift(f,body,p,1)
			f.after(1,func(g):
				g.area(p,275,75*n,name,0,0,GOLD)
				if body.team==1: g.hit(body,(0.2+0.15*(g.ranks[3]+int(g.scepter)))*75*n,name)
			)
		"A046":
			projectile(f,h.pos,v,2500,ICE,func(g,u):
				g.hit(u,60+50*n,name)
				if not g.has(u,"魔免"): g.buff(u,name,4,{"move":-0.4,"armor":-1-n})
			)
		"A226":
			f.area(h.pos,400,25+50*n,name,1,0,ICE)
			for u in f.around(h.pos,400):
				if not f.has(u,"魔免"): f.buff(u,name,6,{"attack":-0.4-0.05*n})
		"A29I":
			f.fx("ring",h.pos,h.pos,1025,ICE,0.82)
			for u in f.around(h.pos,1025):
				f.after(h.pos.distance_to(u.pos)/1250,func(g):
					g.hit(u,110+90*n,name)
					g.disable(u,[1.5,1.8,2.25][n-1])
				)
		"A06O":
			walk_line(f,h.pos,o.dir,h.pos.distance_to(p),150,2000,GOLD,func(g,u,_pos):
				g.hit(u,40+60*n,name)
				g.disable(u,1.65)
			)
			h.pos = p
		"A0H0":
			f.buff(h,"隐身",1.5)
			channel(f,20*n,40*n,0.5,func(g):
				g.buff(h,"隐身",1.5)
				g.area(h.pos,525,12.5*n,name,0,0,GOLD)
			)
		"A06R":
			var times := 4+2*n+2*int(f.scepter)
			channel(f,2,1,2,func(g):
				for i in range(1,times+1):
					var r: int = [0,300,350,400,450,500,550,600,675,700,725,800,850][i]
					g.after((i-1)*0.35,func(t):
						t.area(h.pos,r,110,name,0,0,GOLD)
						for u in t.around(h.pos,r): slow(t,u,name,4,0.3,30)
					)
			)
		"A02S": f.line(o,1000,150,75*n,1200,name,0,0,GOLD)
		"A037": f.buff(v,name,40,{"attack":0.1+0.1*n})
		"A1RD":
			var end: Vector2 = h.pos.move_toward(p,600+150*n)
			var time: float = h.pos.distance_to(end)/950
			f.fx("wave",h.pos,end,125,GOLD,time)
			shift(f,h,end,time)
			walk_line(f,h.pos,o.dir,o.origin.distance_to(end),125,950,GOLD,func(g,u,at):
				var remaining: float = at.distance_to(end)/950
				g.disable(u,remaining)
				shift(g,u,end+o.dir*100,remaining)
				g.after(remaining,func(t):
					t.hit(u,70*n,name)
					slow(t,u,name,2.5,0.4,40)
				)
			)
		"A29L":
			f.fx("ring",h.pos,h.pos,410,DARK,0.5)
			for u in f.around(h.pos,410):
				u.pos = h.pos+h.dir*120
				f.hit(u,75*n-25,name)
				f.disable(u,1.5+0.75*n,"眩晕",true)
		"A136":
			f.fx("warn",p,p,225,ICE,2)
			f.after(2,func(g):
				g.fx("ring",p,p,225,ICE,1.5)
				for u in g.around(p,225):
					if g.has(u,"魔免"): continue
					g.hit(u,60+60*n,name)
					g.disable(u,1.53,"吹起")
					g.after(1.53,func(t): slow(t,u,name,n,0.35))
			)
		"A11N":
			f.state.mark = {"target":v,"at":v.pos}
			f.fx("warn",v.pos,v.pos,75,BLOOD,4)
			f.after(4,func(g): return_to_mark(g))
		"return": return_to_mark(f)
		"A11K":
			var end: Vector2 = o.origin+o.dir*1000
			f.fx("wave",end-o.dir*2000,end,425,ICE,3.1)
			f.fx("warn",end,end,425,ICE,3.1)
			for a in f.around(h.pos,1000,0):
				a.debt = 0.0
				f.buff(a,"朗姆酒",10,{"move":0.1})
				f.after(10,func(g):
					var each: float = a.debt/10
					g.every(10,1,func(t): t.hit(a,minf(each,a.hp-1),"酒醒",3))
				)
			f.after(3.1,func(g): g.area(end,425,300+100*n,name,0,1.4,ICE))
		"A1AA":
			channel(f,1.4,1,1.4,func(g):
				var spirit: Dictionary = g.state.get("spirit",{})
				var magic_at: Vector2 = spirit.pos if g.alive(spirit) else h.pos
				for i in 2:
					var at: Vector2 = h.pos if i==0 else magic_at
					g.area(at,475,70+10*n,name,1 if i==0 else 0,0,GOLD)
				for u in g.around(h.pos,475)+g.around(magic_at,475): g.disable(u,n+1,"睡眠")
			)
		"A1A8":
			var spirit: Dictionary = f.summon(name,0,p,1,0,8.2)
			f.buff(spirit,"无敌",8.2)
			spirit.power = 0.0
			spirit.haste = 0.0
			f.state.spirit = spirit
			f.fx("wave",h.pos,p,275,GOLD,0.5)
			for u in f.around(p,275):
				f.hit(u,30+30*n,name)
				spirit.power += 10 if u.player else 3
				spirit.haste += 0.05 if u.player else 0.01
			f.after(8,func(g): recall(g))
		"recall": recall(f)
		"A1A1":
			f.fx("wave",h.pos,h.pos+o.dir*2400,315,GOLD,3)
			f.after(3,func(g):
				for u in g.around(o.origin,2700):
					var along := clampf((u.pos-o.origin).dot(o.dir),0,2400)
					var center: Vector2 = o.origin+along*o.dir
					if u.pos.distance_to(center)>315: continue
					u.pos = center
					g.hit(u,u.max_hp*0.175,name)
					g.hit(u,u.max_hp*0.175,name,1)
					slow(g,u,name,n+2,[0.3,0.4,0.5][n-1])
					if g.scepter: g.disable(u,n+3,"缴械",true)
			)
		"A05C": f.buff(h,name,16,{"move":0.12+0.08*n,"taken":0.15})
		"A29K":
			var time := 1.3+0.3*n
			f.area(h.pos,375,50*n,name,1,time,ICE)
			for u in f.around(h.pos,375):
				f.after(time,func(g): slow(g,u,name,2,0.2,20))
		"A034":
			f.buff(v,name,25,{"armor":-5-5*n})
			f.buff(v,"显形",25)


func attack(f,source:Dictionary,v:Dictionary,value:float) -> float:
	if source!=f.hero: return value
	match f.code:
		"Otch": source.buffs.erase("强化图腾")
		"Ucrl":
			if f.scepter and f.ranks[3]: cleave(f,v,400,value*0.5,"巨树")
		"UC11":
			if f.has(source,"授予力量"): cleave(f,v,200,value*(0.1+0.1*f.ranks[1]),"授予力量")
		"H06S":
			var n: int = f.ranks[1]
			if n and f.remaining("A13T")==0:
				f.cooldowns.A13T = f.clock+16-3*n
				value += 15*n
				cleave(f,v,400+50*n,value,"潮汐使者")
		"UC91":
			var n: int = f.ranks[2]
			if n: roll_stun(f,v,5+5*n,40+20*n,1,"重击")
		"U00K":
			if f.ranks[2] and not f.has(v,"魔免"): f.buff(v,"腐尸毒",8)
	return value


func incoming(f,v:Dictionary,value:float,_source:Dictionary,kind:int) -> float:
	if f.has(v,"朗姆酒"):
		v.debt += value*0.5
		return 0.5*value
	if f.code=="Ofar" and v==f.hero and kind==1: return maxf(0,value-f.ranks[1]*10)
	return value


func hit(f,v:Dictionary,value:float,source:Dictionary,kind:int,_tag:String) -> void:
	if f.code=="O015" and value>0: v.buffs.erase("睡眠")
	if v!=f.hero or source.team!=1: return
	if f.code=="Ofar" and f.ranks[1]:
		var trigger: float = f.stat(v,"shell")+value
		f.buff(v,"海妖外壳",6,{"shell":trigger})
		if trigger>=650-50*f.ranks[1]:
			purge(v)
			v.buffs.erase("海妖外壳")
			f.floating(v,"净化",ICE)
	if f.code=="Ucrl" and kind==1 and f.ranks[2] and source.pos.distance_to(v.pos)<=300:
		var n: int = f.ranks[2]
		roll_stun(f,source,5+n*5,15+10*n,0.75+n*0.25,"崎岖外表",0)


func death(f,v: Dictionary,_source: Dictionary) -> void:
	if f.code=="U00K" and f.has(v,"腐尸毒"):
		f.area(v.pos,400,[90,130,170,220][f.ranks[2]-1],"腐尸毒",0,0,NATURE)
