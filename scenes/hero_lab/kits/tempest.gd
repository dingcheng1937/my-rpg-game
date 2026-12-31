extends "res://scenes/hero_lab/kits/kit.gd"


func start(f) -> void:
	if f.code=="Ulic": bench_creep(f)
	pulse(f)


func pulse(f) -> void:
	if f.code=="Hvwd" and f.ranks[2]:
		aura(f,"命令光环",900,{"attack":0.04+0.08*f.ranks[2]})
	if f.code=="Hmkg" and f.scepter and f.casts.size()>4:
		f.casts[4].cost = floori(f.hero.mp*0.6)


func allow(f,o: Dictionary) -> bool:
	if o.id=="A053" and creep(f,0,f.hero.pos,400).is_empty(): return f.fail("黑暗仪式需要附近的友方小兵")
	return true


func commands(f,s: Array) -> void:
	match f.code:
		"Hvwd":
			setup(s,"ugsu",[
				"魔法箭命中后造成伤害，眩晕 1.45 至 1.75 秒。",
				"恐怖波沿直线前进，减少敌人 3 至 6 护甲并造成伤害。",
				"提高 900 范围内友军的基础攻击力，最多 36%。",
				"与目标交换位置，穿透魔免。神杖缩短冷却。"])
		"Hmbr":
			setup(s,"ugss",[
				"闪电在敌人之间跳跃，单次施法不会重复命中。",
				"点击地面电击最近的敌方英雄，短暂眩晕并提供视野。",
				"每次施法对 1200 内的敌人按当前生命造成额外魔法伤害。",
				"打击所有敌方英雄。神杖提高伤害。"])
		"Orkn":
			setup(s,"uuug",[
				"从目标向周围放电，最多击中 1、3、5、7 个敌人。",
				"变形并禁止攻击与施法，持续 1.25 至 3.5 秒。",
				"持续施法束缚敌人，最多 5 秒，每秒 40 点伤害。",
				"召唤 10 根魔免蛇棒，自动攻击。神杖增加射程与伤害。"])
		"UC18":
			setup(s,"guuu",[
				"直线击飞敌人，落地后伤害并眩晕。",
				"把目标变成无害小动物，持续 2.5 至 4 秒。",
				"持续施法 5 秒吸取魔法，每 0.1 秒一次。",
				"施法 0.25 秒后造成 600 至 850 伤害。神杖可打击 200 范围。"])
		"Ulic":
			setup(s,"uaau",[
				"伤害并减速范围内的敌人，对主目标额外造成伤害。",
				"友方获得额外护甲，攻击被保护者的敌人会被减速。",
				"牺牲附近友军小兵，按其当前生命恢复魔法。",
				"在相距 600 以内的敌人间弹射 10 次。神杖解除次数限制。"])
		"UC01":
			setup(s,"ugsg",[
				"飞镖命中后持续减速并每 3 秒造成伤害。",
				"向落点瞬移，距离上限 1300。",
				"尖叫攻击周围 475 以内的敌人。",
				"锥形纯粹伤害，射程 900。神杖提高伤害并缩短冷却。"])
		"H0DO":
			setup(s,"usug",[
				"带有自身智力 1.6 倍额外伤害的追踪弹。",
				"自动追踪最近的敌方英雄，命中后伤害并减速周围单位。",
				"沉默敌人，提高目标承受的魔法伤害 30% 至 45%。",
				"2.2 秒内分 22 次由区域内敌方英雄分摊。神杖缩短冷却。"])
		"Hmkg":
			setup(s,"uuas",[
				"命中时眩晕 1.5 秒，多重施法可追加爆轰。",
				"持续灼烧并减速，学习大招后扩大范围和距离。",
				"提高友军移速和攻速 30 秒。群体模式优先给友方英雄。",
				"有机会施法 2 至 4 次。神杖提供消耗当前蓝量 60% 的额外爆轰。"])
	if f.code=="Hmkg":
		var r: int = f.ranks[3]
		s[0].cost += 20*r
		s[0].cd -= 2*r
		s[1].reach += 150*r
		s[2].cd -= 5*r
		if f.scepter:
			f.extra("A2KQ","未精通的火焰爆轰","D",1,floori(f.hero.mp*0.6),6,475,f.hero.base.cast)
			s[-1].mana_ratio = 0.6
	if f.scepter:
		match f.code:
			"Hvwd": s[3].cd = 10
			"Orkn": s[3].reach = 600
			"UC18": s[3].cd = [100,60,20][maxi(0,s[3].rank-1)]
			"Ulic": s[3].reach = 850
			"UC01": s[3].cd = 40
			"H0DO": s[3].cd = [20,10,0][maxi(0,s[3].rank-1)]

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	if f.code=="Hmbr" and f.ranks[2]:
		for unit in f.around(h.pos,1200):
			f.hit(unit,unit.hp*(0.03+0.02*f.ranks[2]),"静电场")
	match o.id:
		"A02A": f.blast(v,25+75*n,name,0,1.35+0.1*n,1250,DARK)
		"A17O":
			walk_line(f,h.pos,o.dir,2000,325,2000,DARK,func(g,u,_at):
				if not g.has(u,"魔免"):
					g.hit(u,10+20*n,name,2)
					g.buff(u,name,8,{"armor":-2-n})
			)
		"A0IN":
			f.fx("bolt",h.pos,v.pos,40,DARK)
			h.pos = v.pos
			v.pos = o.origin
			f.disable(v,0.1,"眩晕",true)
		"A020":
			var visited := []
			var current := v
			var origin: Vector2 = h.pos
			for i in [5,7,9,15][n-1]:
				if current.is_empty(): break
				var victim := current
				var from: Vector2 = origin
				f.after(i*0.25,func(g):
					g.fx("bolt",from,victim.pos,40,ICE)
					g.hit(victim,[85,100,115,145][n-1],name)
				)
				visited.append(current)
				origin = current.pos
				current = f.nearest(origin,1,500,visited)
		"A2WQ":
			var choices := heroes(f,p,325)
			if not choices.is_empty(): f.blast(choices.front(),[100,175,275,350][n-1],name,0,0.2)
			elif p.distance_to(v.pos)<150: f.blast(v,[100,175,275,350][n-1],name,0,0.2)
		"A29G":
			for u in heroes(f,h.pos,99999):
				f.blast(u,340+100*n if f.scepter else 100+125*n,name)
				f.buff(u,"显形",3)
		"A010":
			var pool: Array = f.around(v.pos,500)
			pool.erase(v)
			pool.push_front(v)
			for u in pool.slice(0,2*n-1): f.blast(u,80+60*n,name)
		"A0RX": f.disable(v,0.5+0.75*n,"变羊")
		"A00P":
			if f.has(v,"魔免"): return
			var time := 2+0.75*n
			hold(f,v,"眩晕",time)
			channel(f,time,8+3*n,0.25,func(g):
				g.fx("bolt",h.pos,v.pos,33,GOLD,0.25)
				g.hit(v,10,name)
			)
		"A00H":
			for i in 10:
				var offset := Vector2.from_angle(i*TAU/10)*85
				var snake := ward(f,name,p+offset,135+15*n,70+20*n if f.scepter else 30+15*n,45 if f.scepter else 40,650)
				snake.base.low -= 4
		"A0X5":
			walk_line(f,h.pos,o.dir,825,125,1600,GOLD,func(g,u,_at):
				if not g.has(u,"魔免"):
					g.disable(u,0.52,"吹起")
					g.after(0.52,func(t):
						t.hit(u,20+60*n,name)
						t.disable(u,0.5*n)
					)
			)
		"A0MN": f.disable(v,2+0.5*n,"变羊")
		"A02N":
			if f.has(v,"魔免"): return
			channel(f,5,50,0.1,func(g):
				if not g.alive(v) or v.pos.distance_to(h.pos)>1200:
					g.stop()
					return
				g.fx("shot",v.pos,h.pos,30,ICE,0.25)
				g.heal(h,drain(v,[2,4,6,12][n-1]),true)
			)
		"A095":
			f.fx("bolt",h.pos,v.pos,55,BLOOD)
			f.after(0.25,func(g):
				if g.scepter: g.area(v.pos,200,575+150*n,name,0,0,BLOOD)
				else: g.hit(v,475+125*n,name)
			)
		"A07F":
			f.hit(v,50*n,name)
			f.area(p,200,50+25*n,name,0,0,ICE)
			for u in f.around(p,200): slow(f,u,name,4,0.3,20)
		"A08R": f.buff(f.ally(),name,40,{"armor":1+2*n})
		"A053":
			var meal := creep(f,0,h.pos,400)
			f.heal(h,meal.hp*(0.1+0.15*n),true)
			f.hit(meal,meal.hp,name,3)
		"A05T":
			f.disable(v,0.01,"眩晕",true)
			chain(f,h.pos,v,10 if not f.scepter else 100000,190+90*(n+int(f.scepter)))
		"A0Q7":
			projectile(f,h.pos,v,900,DARK,func(g,u):
				g.hit(u,25+25*n,name)
				dot(g,u,5,3,20+10*n,name)
				for i in 5:
					g.after(3.0*i,func(t):
						slow(t,u,name,3,(0.1+0.1*n)*(1-i*0.2))
					)
			)
		"A0ME":
			h.pos = o.origin.move_toward(p,1300)
			f.fx("cast",h.pos,h.pos,90,BLOOD)
		"A04A":
			for u in f.around(h.pos,475): f.blast(u,[85,165,225,300][n-1],name,0,0,900,DARK)
		"A306": f.line(o,900,100,200+125*n if f.scepter else 190+100*n,1100,name,2,0,BLOOD,450)
		"A2BE": f.blast(v,40+20*n+1.6*h.base.int,name,0,0,500,GOLD)
		"A2IT":
			var nearest := {}
			for u in heroes(f,h.pos,1600):
				if nearest.is_empty() or h.pos.distance_to(u.pos)<h.pos.distance_to(nearest.pos): nearest=u
			if nearest.is_empty(): return
			projectile(f,h.pos,nearest,800,ICE,func(g,u):
				g.area(u.pos,250,60*n,name,0,0,ICE)
				for foe in g.around(u.pos,250): slow(g,foe,name,4,0.25+0.05*n)
			)
		"A2HN":
			if f.has(v,"魔免"): return
			f.disable(v,2+n,"沉默")
			f.buff(v,name,2+n,{"magic_amp":0.25+0.05*n})
		"A2BG":
			f.fx("warn",p,p,195,ICE,2.2)
			f.every(22,0.1,func(g):
				var pool := heroes(g,p,195).filter(func(u): return not g.has(u,"魔免"))
				for u in pool:
					g.fx("bolt",u.pos-Vector2(0,250),u.pos,20,GOLD,0.12)
					g.hit(u,(200+400*n)/float(pool.size())/22.0,name)
			)
		"A04W","A2KQ":
			var times := multi(f)
			f.every(times,0.6,func(g):
				g.blast(v,275 if o.id=="A2KQ" else 55*n,name,0,1.5,0,FIRE)
			,0)
		"A011":
			var r: int = f.ranks[3]
			var targets: Array = f.around(v.pos,150*r) if r else [v]
			if r>0 and multi(f)>1:
				var other: Dictionary = f.nearest(h.pos,1,o.reach,targets)
				if not other.is_empty(): targets.append(other)
			for u in targets:
				projectile(f,h.pos,u,1000,FIRE,func(g,a):
					slow(g,a,name,4+n,0.18+n*0.02)
					dot(g,a,4+n,1,18+8*n,name)
				)
		"A083":
			var targets: Array = f.around(h.pos,900,0)
			targets.erase(f.ally())
			targets.push_front(f.ally())
			for u in targets.slice(0,multi(f)): f.buff(u,name,30,{"ias":10+10*n,"move":0.08+0.02*n})


static func chain(f,from: Vector2,unit: Dictionary,left:int,power:float) -> void:
	if left<=0: return
	projectile(f,from,unit,675,ICE,func(g,u):
		g.hit(u,power,"连环霜冻")
		slow(g,u,"连环霜冻",4,0.3,20)
		var next: Dictionary = g.nearest(u.pos,1,600,[u])
		if not next.is_empty():
			g.after(0.2,func(q): chain(q,u.pos,next,left-1,power))
	)


static func multi(f) -> int:
	var n: int = f.ranks[3]
	var r: float = f.random.randf()*100
	var count := 1
	if n==3 and r<12.5: count=4
	elif n>=2 and r<10+5*n: count=3
	elif n>0 and r<30+10*n: count=2
	if count>1: f.floating(f.hero,"多重 ×%d" % count,GOLD)
	return count


func attack(f,source: Dictionary,v: Dictionary,value: float) -> float:
	if f.has(v,"霜冻护甲"): slow(f,source,"霜冻",2,0.3,20)
	return value


func death(f,v: Dictionary,source: Dictionary) -> void:
	if f.code=="Hvwd" and f.ranks[2]>0 and v==f.hero and source.team==1:
		f.buff(source,"复仇",99999,{"attack":-0.04-0.08*f.ranks[2]})
