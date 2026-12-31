extends "res://scenes/hero_lab/kits/kit.gd"


func start(f) -> void:
	var n: int = f.ranks[2]
	if f.code=="E004": bench_creep(f)
	if n>0:
		match f.code:
			"Usyl": f.buff(f.hero,"瞄准",99999,{"reach":100*n})
			"EC77": f.buff(f.hero,"腐蚀外表",99999,{"resist":0.75*(0.05+0.05*n)})
	pulse(f)


func pulse(f) -> void:
	var h: Dictionary = f.hero
	var n: int = f.ranks[2]
	if not f.alive(h): return
	match f.code:
		"E005":
			if n: aura(f,"月之祝福",900,{"dmg":6+8*n})
		"Nbrn":
			var extra: int = (20+20*f.ranks[3]) if f.ranks[3] and heroes(f,h.pos,400).is_empty() else 0
			attribute(h,"agi",extra-f.state.get("mark",0))
			f.state.mark = extra
			if n:
				for u in f.around(h.pos,99999,0):
					if u.base.reach>200 and (u.player or f.has(h,"全军强击")):
						f.buff(u,"强击光环",0.25,{"dmg":floori(h.base.agi*(0.12+n*0.06))})
		"N0EG":
			if f.has(h,"风行者"):
				for u in f.around(h.pos,300): slow(f,u,"风行者",0.4,[0.08,0.16,0.24,0.3][n-1])
		"E004":
			if not f.has(h,"隐身"): h.buffs.erase("疾风步")


func allow(f,o: Dictionary) -> bool:
	if o.id=="A04Q" and creep(f,0,f.hero.pos,400).is_empty() and creep(f,1,f.hero.pos,400).is_empty():
		return f.fail("死亡契约需要附近的小兵")
	if o.id in ["A026","A2UO","A09V"] and f.hero.ready>f.clock+f.EPS: return f.fail("等待攻击间隔")
	return true


func commands(f,s: Array) -> void:
	match f.code:
		"E005":
			setup(s,"usss",[
				"月光打击，造成 75 至 300 伤害并眩晕 0.6 秒。",
				"月刃在附近单位之间弹射，每次伤害降低 35%。",
				"周围友方英雄获得 14 至 38 点攻击力。",
				"每束月光的伤害等于月光技能伤害，单目标最多 4 束，神杖解除限制。"])
		"Usyl":
			setup(s,"gssu",[
				"范围内持续 10 秒造成伤害并减速。最多储存三发，每 40 秒补一发。",
				"40% 几率造成 15 至 90 额外伤害并短暂减速。",
				"永久提升 100 至 400 射程。",
				"瞄准后发射子弹，造成 355 至 655 魔法伤害和短暂眩晕。"])
		"Nbrn":
			setup(s,"ugss",[
				"发射一支霜冻之箭，减缓目标 15% 至 60% 移速。",
				"击退并沉默敌人 3 至 6 秒。距离越近，击退越远。",
				"按敏捷提升远程友方英雄攻击力。主动开启后惠及所有远程友军 30 秒。",
				"400 范围内没有敌方英雄时提高 40、60、80 敏捷。"])
		"N0EG":
			setup(s,"ugsu",[
				"将目标和身后敌人捆在一起。没有可绑定单位时只短暂眩晕。",
				"蓄力一秒射出强力箭，穿过每个单位伤害减少 10%。",
				"免疫普通攻击，移速提高 50% 并减速周围敌人。",
				"对指定敌人获得极高攻速，持续 20 秒。神杖减轻伤害惩罚。"])
		"N01V":
			setup(s,"sgfs",[
				"攻击 625 内敌人。190 内随机一名敌人再受 75% 伤害。",
				"直线飞行命中第一个敌人。距离越远伤害和眩晕时间越高。",
				"朝当前面向跳跃，落地后提高友方攻速和移速。",
				"友军逐渐隐入夜色，攻击会解除隐身。"])
		"E004":
			setup(s,"suss",[
				"提升 130 攻速，持续 4 至 10 秒。",
				"单发灼热箭附加 30 至 60 点攻击伤害。",
				"进入隐身并获得移速。发动攻击后解除。",
				"吞食小兵，按其当前生命获得额外生命和攻击，持续 35 秒。"])
		"E02N":
			setup(s,"susg",[
				"持续三秒，向 400 以内敌人发射共 30 枚火箭。",
				"延迟三秒后追踪敌人，飞行越远伤害越高。",
				"接下来 3 至 6 次攻击同时打击 1000 内的其他敌人。",
				"飞弹在第 2 秒和第 4 秒落下，第二波减速更强，神杖可全图施放。"])
		"EC77":
			setup(s,"ussu",[
				"附毒攻击降低两秒移速和攻速，并每秒造成毒伤。",
				"目标损失生命越多，普攻额外伤害越高。",
				"增加魔法抗性，受到伤害时使敌人中毒并减速。",
				"对目标持续造成五秒毒伤和强减速，神杖降低消耗与冷却。"])
	match f.code:
		"Usyl":
			s[0].cost = 50
			s[0].reach = 1800
			stock(f,s[0],3)
			s[3].point = 0.01 if f.scepter else [1.7,1.65,1.5][maxi(0,s[3].rank-1)]
			if f.scepter: s[3].reach += 500
		"N0EG":
			if f.scepter: s[3].cd=15
		"E02N":
			if f.scepter: s[3].reach=99999
		"EC77":
			if f.scepter:
				s[3].reach=900
				s[3].cost=125
				s[3].cd=12
	if f.code in ["EC77","Nbrn","E004"]:
		var arrow: Dictionary = s[1 if f.code=="E004" else 0]
		arrow.point = f.hero.base.hit*f.attack_period(f.hero)/f.hero.base.bat

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A042": f.blast(v,75*n,name,0,0.6,0,ICE)
		"A054":
			var counts := {}
			var max_hits := 99 if f.scepter else 4
			var rays := 2+4*n if f.scepter else 2+3*n
			f.every(rays,0.3 if f.scepter else 0.6,func(g):
				if not g.alive(h): return
				var options: Array = g.around(h.pos,700).filter(func(u): return counts.get(u.get("number",-1),0)<max_hits and not g.has(u,"魔免"))
				var unit := random_unit(g,options)
				if unit.is_empty(): return
				if not unit.has("number"): unit.number = g.units.find(unit)
				counts[unit.number] = counts.get(unit.number,0)+1
				g.fx("bolt",unit.pos-Vector2(0,280),unit.pos,35,ICE)
				g.hit(unit,75*g.ranks[0],name)
			,0)
		"A2ZO":
			consume_charge(f,o.skill,3,40)
			f.fx("warn",p,p,475,GOLD,1.2)
			f.every(10,1,func(g):
				g.fx("ring",p,p,475,GOLD,1)
				for u in g.around(p,475):
					slow(g,u,name,1.2,0.1+0.05*n)
					if not g.has(u,"弹片"):
						g.hit(u,12*n,name)
						g.buff(u,"弹片",0.99)
			,1.2)
		"A04P": f.blast(v,205+150*n,name,0,0.01,2500,GOLD)
		"A026":
			orb(f,v)
			projectile(f,h.pos,v,1000,ICE,func(g,u): slow(g,u,name,1.5 if u.player else 7,0.15*n))
		"A2WF":
			walk_line(f,h.pos,o.dir,900,250,2000,ICE,func(g,u,_p):
				if not g.has(u,"魔免"):
					g.disable(u,n+2,"沉默")
					var shift_by: float = clampf(450.0-(u.pos.distance_to(o.origin))*0.5,0,450)
					shift(g,u,u.pos+o.dir*shift_by,0.4+0.1*n)
			)
		"A2O2": f.buff(h,"全军强击",30)
		"A12J":
			projectile(f,h.pos,v,1650,NATURE,func(g,u):
				var behind: Array = g.around(u.pos,575)
				behind.erase(u)
				var caught := false
				for foe in behind:
					if u.pos.direction_to(foe.pos).dot(o.dir)<0.9: continue
					g.fx("bolt",u.pos,foe.pos,26,NATURE,1)
					g.disable(foe,0.75+0.75*n)
					caught = true
					break
				g.disable(u,0.75+0.75*n if caught else 0.75)
			)
		"A12K":
			channel(f,1,1,1,func(g):
				var shot := {"damage":40+80*n}
				walk_line(g,o.origin,o.dir,2600,125,3000,NATURE,func(t,u,_at):
					t.hit(u,shot.damage,name)
					shot.damage*=0.9
				)
			)
		"A14I": f.buff(h,name,n+2,{"move":0.5,"evade":1})
		"A12P":
			f.state.focus = v
			var reduction := 0.45-0.15*n if f.scepter else 0.6-n*0.1
			f.buff(h,name,20,{"ias":500,"attack":-reduction})
		"A0KV":
			for u in f.around(h.pos,625):
				projectile(f,u.pos-Vector2(0,300),u,500,GOLD,func(g,t): g.hit(t,75*n,name))
			f.after(0.8,func(g):
				var extra := random_unit(g,g.around(h.pos,190))
				if not extra.is_empty(): g.blast(extra,0.75*75*n,name,0,0,1000,GOLD)
			)
		"A0L8":
			walk_line(f,h.pos,o.dir,3000,140,900,ICE,func(g,u,where):
				var tier := clampi(floori(where.distance_to(o.origin)/150),1,11)-1
				g.hit(u,n*90-40+14*tier,name)
				g.disable(u,maxf(0.01,tier*0.5))
			,true)
		"A0LN":
			var end: Vector2 = h.pos+o.dir*(500+100*n)
			shift(f,h,end,0.6)
			f.after(0.6,func(g): aura(g,name,775,{"ias":8*n,"move":0.04*n},0,10))
		"A0KU":
			var fade := 3.0-0.5*n
			f.after(fade,func(g): aura(g,"隐身",99999,{},0,15-fade))
		"A030": f.buff(h,name,2+2*n,{"ias":130})
		"A2UO": orb(f,v,20+10*n)
		"A025":
			f.buff(h,"隐身",15+5*n)
			f.buff(h,name,15+5*n,{"move":0.11*n})
		"A04Q":
			var meal := creep(f,1,h.pos,400)
			if meal.is_empty(): meal = creep(f,0,h.pos,400)
			var bonus: float = meal.hp*(0.35+0.15*n)
			f.hit(meal,meal.hp,name,3)
			h.max_hp += bonus
			h.hp += bonus
			f.buff(h,name,35,{"dmg":bonus*0.1})
			f.after(35,func(g):
				h.max_hp-=bonus
				if g.alive(h): h.hp=clampf(h.hp-bonus,1,h.max_hp)
			)
		"A1SO":
			f.every(30,0.1,func(g):
				if g.alive(h):
					var target := random_unit(g,g.around(h.pos,400))
					if not target.is_empty(): g.blast(target,7+4*n,name,0,0,1000,FIRE)
			)
		"A1SQ":
			f.fx("warn",v.pos,v.pos,110,FIRE,3.0)
			f.after(3,func(g):
				var gap := clampf(o.origin.distance_to(v.pos)/1500,0,1)
				projectile(g,o.origin,v,400,FIRE,func(t,u):
					t.hit(u,lerpf(50,125*n,gap),name)
					t.disable(u,2+0.2*n)
				)
			)
		"A229":
			f.state.flak = 2+n
			f.buff(h,name,15)
		"A1T5":
			f.fx("warn",p,p,600,FIRE,2)
			for i in 2:
				f.after(2+i*2,func(g):
					g.area(p,600,200+50*n if i==0 else 50+50*n+75*int(g.scepter),name,0,0,FIRE)
					for u in g.around(p,600): slow(g,u,name,2 if i==0 else 3,0.3+i*0.3)
				)
		"A09V":
			orb(f,v)
			projectile(f,h.pos,v,1000,NATURE,func(g,u): poison(g,u,name,2,4+6*n,0.1*n))
		"A080":
			projectile(f,h.pos,v,1200,NATURE,func(g,u): poison(g,u,name,5,[60,100,145][n-1],0.2+0.2*n))


static func poison(f,u: Dictionary,tag:String,secs:int,power:float,amount:float) -> void:
	if f.has(u,"魔免"): return
	slow(f,u,tag,secs,amount,100*amount)
	var marker := "dot_"+tag
	if u.get(marker,false): return
	u[marker] = true
	poison_tick(f,u,tag,marker,power)


static func poison_tick(f,u: Dictionary,tag:String,marker:String,power:float) -> void:
	f.after(1.0,func(g):
		if not g.alive(u) or not u.buffs.has(tag): return
		g.hit(u,power,tag)
		if g.has(u,tag): poison_tick(g,u,tag,marker,power)
		else: u.erase(marker)
	)


func attack(f,source: Dictionary,v: Dictionary,value: float) -> float:
	if source!=f.hero: return value
	source.buffs.erase("隐身")
	match f.code:
		"E02N":
			if f.has(source,"高射火炮"):
				arrows(f,source,v,1000,999)
				f.state.flak -= 1
				if f.state.flak==0: source.buffs.erase("高射火炮")
		"Usyl":
			if f.ranks[1] and roll(f,40):
				projectile(f,source.pos,v,1000,GOLD,func(g,u): slow(g,u,"爆头",0.5,1,100))
				return value+25*f.ranks[1]-10
		"N0EG":
			if v!=f.state.get("focus",{}): source.buffs.erase("集中火力")
		"EC77":
			var tiers := clampi(floori((1.0-v.hp/v.max_hp)*5),0,4)
			return value+f.ranks[1]*2.5*(1<<tiers)*(1.0 if v.player else 0.5)
	return value


func landed(f,source: Dictionary,v: Dictionary,dealt:float) -> void:
	if f.code!="E005" or source!=f.hero or not f.ranks[1]: return
	var current := v
	var seen := [v]
	var hits: int = [1,2,3,6][f.ranks[1]-1]
	for i in hits:
		var next: Dictionary = f.nearest(current.pos,1,500,seen)
		if next.is_empty(): next = f.nearest(current.pos,1,500,[current])
		if next.is_empty(): break
		var origin: Vector2 = current.pos
		f.after(i*0.22,func(g): projectile(g,origin,next,1100,ICE,func(t,u):
			t.hit(u,dealt*pow(0.65,i+1),"月刃",1)
		))
		seen.append(next)
		current = next


func hit(f,v: Dictionary,_value:float,source:Dictionary,_kind:int,_tag:String) -> void:
	if f.code=="EC77" and v==f.hero and source.team==1 and f.ranks[2] and source.pos.distance_to(v.pos)<=1400:
		var amount: int = 5+5*f.ranks[2]
		poison(f,source,"腐蚀外表",4,amount,amount*0.01)
