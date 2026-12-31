extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	match f.code:
		"E01Y":
			f.state.traps = []
			if f.ranks[2]: f.buff(f.hero,"灵能之刃",99999,{"reach":60*f.ranks[2]})
		"N0M0": f.state.sparks = []
		"N0MU": f.state.rocks = []
		"U00P":
			f.hero.max_mp += 75*f.ranks[2]
			f.hero.mp = f.hero.max_mp


func allow(f,o:Dictionary) -> bool:
	match o.id:
		"A0LZ","A0OI":
			if f.hero.ready>f.clock: return f.fail("尚未到攻击间隔")
		"A0RQ":
			if f.state.traps.is_empty(): return f.fail("先放置灵能陷阱")
		"A2JL":
			if f.state.sparks.is_empty(): return f.fail("先放置火之余烬")
		"A2QI":
			if rock(f,o.point,225).is_empty() and f.nearest(o.point,0,200,[f.hero]).is_empty():
				return f.fail("先放置残岩，或瞄准友军")
		"A2UU":
			if not rock(f,f.hero.pos,170).is_empty(): o.reach = 0
		"A0CC":
			if o.victim==f.hero: return f.fail("只能连接其他单位")
	return true


static func rock(f,where:Vector2,dist:float) -> Dictionary:
	var best := {}
	for u in f.state.rocks:
		if not f.alive(u): continue
		var d := where.distance_to(u.pos)
		if d<=dist:
			best = u
			dist = d
	return best


func pulse(f) -> void:
	match f.code:
		"E01Y":
			if f.has(f.hero,"隐身") and f.hero.pos!=f.state.hidden_at: f.hero.buffs.erase("隐身")
		"N0M0":
			for unit in f.state.sparks.duplicate():
				if not f.alive(unit): f.state.sparks.erase(unit)
		"N0MU":
			for unit in f.state.rocks.duplicate():
				if not f.alive(unit): f.state.rocks.erase(unit)
			for u in f.around(f.hero.pos,99999):
				if not f.has(u,"磁化"): continue
				var stone := rock(f,u.pos,300)
				if not stone.is_empty() and not stone.player:
					stone.hp = 0
					f.fx("ring",stone.pos,stone.pos,600,NATURE)
					for t in f.around(stone.pos,600): magnet(f,t)
		"H00H":
			var w: Dictionary = f.state.get("ward",{})
			if f.alive(w):
				for u in f.around(w.pos,1600): f.buff(u,"幽冥守卫",0.25,{"mana":-1.5*f.ranks[2]})


static func ball_step(f,path:Dictionary) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h) or h.mp<1: return
	var dist := minf(path.left,25+25*path.n)
	path.left -= dist
	path.length += dist
	h.pos += path.dir*dist
	drain(h,dist*(12+0.007*h.max_mp)/100)
	f.fx("ring",h.pos,h.pos,125,ICE,0.16)
	for v in f.around(h.pos,125+75*path.n):
		if v not in path.seen:
			path.seen.append(v)
			f.hit(v,path.length*(4+4*path.n)/100,"球状闪电")
	if path.left>0 and h.mp>=1:
		f.buff(h,"无敌",0.06)
		f.after(0.04,func(g): ball_step(g,path))
	else: h.buffs.erase("无敌")


static func magnet(f,u:Dictionary) -> void:
	if f.has(u,"魔免"): return
	u.magnet_at = f.clock
	var token: float = f.clock
	f.buff(u,"磁化",6)
	f.every(12,0.5,func(g):
		if u.magnet_at==token: g.hit(u,12.5*(1+g.ranks[3]),"磁化")
	)


static func curse(f,v:Dictionary,n:int) -> void:
	if not n or f.has(v,"魔免"): return
	f.buff(v,"静默诅咒",6.01)
	var token: float = f.clock
	v.curse_time = token
	f.every(6,1,func(g):
		if g.has(v,"静默诅咒") and v.curse_time==token:
			drain(v,8*n)
			g.hit(v,5+15*n,"静默诅咒")
	)


static func last_word(f,v:Dictionary,expired:bool) -> void:
	var n: int = f.ranks[2]
	v.buffs.erase("遗言")
	f.hit(v,100+50*n,"遗言")
	f.disable(v,2+n,"沉默")
	if expired: f.disable(v,2+n,"缴械")


static func roll_step(f,path:Dictionary) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h) or f.disabled(h): return
	var stone := rock(f,h.pos,160)
	if f.alive(stone) and not stone.player and not path.fast:
		stone.hp = 0
		path.fast = true
		path.left += 800
	var d := minf(80 if path.fast else 40,path.left)
	h.pos += path.dir*d
	path.left -= d
	f.fx("ring",h.pos,h.pos,110,NATURE,0.2)
	for u in f.around(h.pos,130):
		if u in path.seen: continue
		path.seen.append(u)
		f.hit(u,100,"翻滚巨石")
		if u.player:
			if path.fast: slow(f,u,"滚石",2,0.8,80)
			h.pos = u.pos+path.dir*80
			return
	if path.left>0: f.after(0.04,func(g): roll_step(g,path))



func commands(f,s: Array) -> void:
	match f.code:
		"H00S":
			setup(s,"susg",[
				"原地留下残影，附近有敌人时爆炸，最多存在 12 秒。",
				"将敌人向自身拉近，自身减速 50% 持续 3 秒。",
				"施法后强化下一次普通攻击，触发范围伤害和减速。",
				"消耗起步魔法后向落点飞行。路程越远，伤害和消耗越高，魔法耗尽即停。"])
		"E01Y":
			setup(s,"sssg",[
				"伤害格挡与攻击加成分别计数，各可触发 3 至 6 次。",
				"原地隐身。移动会解除，破隐攻击附加伤害并减甲 10 秒。",
				"提高射程，攻击波及主目标身后直线上的敌人。",
				"放下陷阱，按引爆键触发，蓄力四秒后减速达到 50%。"])
		"N00B":
			setup(s,"gssg",[
				"向前发出幻象法球，飞行过程中可按幻象转移抵达法球位置。",
				"伤害 400 范围敌人并沉默。",
				"短暂离开战场，免受伤害，再按停止或移动提前返回。",
				"束缚区域内敌方英雄，离开中心 600 后断裂，追加伤害与眩晕。"])
		"N0M0":
			setup(s,"sgsg",[
				"随机束缚两个附近敌人并持续造成伤害。",
				"快速攻击区域内每个敌人各一次，结束后回到起点。",
				"吸收魔法伤害，护盾仍在时每秒灼烧周围敌人。",
				"放置余烬，每 35 秒补一层。按激活键对所有余烬位置爆炸并抵达指定余烬。"])
		"N0MU":
			setup(s,"gggs",[
				"击飞近处单位或残岩并伤害路径敌人。踢出的残岩还能眩晕。",
				"延迟 0.6 秒滚动，撞到残岩时加速并滚得更远，遇到英雄停下。",
				"拉回选中的残岩或队友。沿路沉默敌人，残岩造成额外伤害。",
				"磁化附近敌人 6 秒，消耗邻近残岩，刷新并向周围扩散。"])
		"N01A":
			setup(s,"guus",[
				"每秒扣血和魔法，持续 6 秒，目标施法会终止诅咒。",
				"普通攻击附加智力 30% 至 90% 的纯粹伤害。",
				"五秒内施法立即触发伤害和沉默，超时未施法则额外缴械。",
				"全场沉默，神杖同时施加当前等级的静默诅咒。"])
		"U00P":
			setup(s,"ubsg",[
				"按施放后剩余魔法追加纯粹伤害，对召唤物与幻象额外加伤。",
				"禁锢敌人或队友，暂时窃取敌方英雄智力 50 秒。",
				"增加魔法上限，施法时有 40% 几率恢复魔法。",
				"按双方智力差计算伤害，差距小的敌人损失剩余魔法的 75%。"])
		"H00H":
			setup(s,"gbsb",[
				"短暂延迟后在 400 范围内爆炸。",
				"使目标虚无，不能普攻也不受物理伤害，提高受到的魔法伤害。",
				"压制 1600 内敌人回蓝，敌方施法时按其耗蓝造成伤害。",
				"引导最多 10 秒。汲取敌人生命，满血后转为回蓝，也可向友军输送生命。"])
	match f.code:
		"H00S": s[3].cost = 15+0.07*f.hero.max_mp
		"E01Y":
			if s[3].rank:
				f.extra("A0RQ","引爆陷阱","T",s[3].rank,0,0.5,99999)
				s[-1].target = "ground"
				s[-1].tip = "引爆最接近所选落点的灵能陷阱。"
		"N00B":
			if f.state.has("orb"):
				f.extra("A0SA","幻象转移","E",s[0].rank,0,5)
				s[-1].target = "self"
				s[-1].tip = "瞬移到飞行中的幻象法球。"
		"N0M0":
			stock(f,s[3],3)
			if s[3].rank:
				f.extra("A2JL","激活余烬","R",s[3].rank,150,0,99999)
				s[-1].target = "ground"
				s[-1].tip = "依次穿过所有余烬，最终到达距离落点最近的一枚。"
		"N0MU":
			f.extra("A2TH","残岩","E",1,0,0,1100)
			stock(f,s[-1],6)
			s[-1].target = "ground"
			s[-1].tip = "在地面放下残岩，最多六枚，每 30 秒恢复一枚。"
			if f.scepter:
				f.extra("A2S9","石化","W",1,150,45,600)
				s[-1].tip = "使敌人成为可移动的残岩，三秒后解除并造成范围伤害。"
		"U00P":
			if f.scepter: s[3].reach += 100
		"H00H":
			if f.scepter:
				s[3].cd = 0
				s[3].reach = 1000

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	if f.code=="H00S" and f.ranks[2]: f.buff(h,"超负荷",99999)
	if f.code=="U00P" and f.ranks[2] and roll(f,40):
		f.heal(h,h.max_mp*(0.05+0.05*f.ranks[2]),true)
	match o.id:
		"A14P":
			var image := ward(f,"残影",h.pos,1,0,12)
			image.code = f.code
			image.kind = "幻象"
			f.buff(image,"无敌",12)
			f.every(110,0.1,func(g):
				if g.alive(image) and not g.around(image.pos,235).is_empty():
					image.hp = 0
					g.area(image.pos,260,100+40*n,name,0,0,ICE)
			,1)
		"A14R":
			var time := 0.5+0.5*n
			f.disable(v,time)
			slow(f,h,name,3,0.5)
			if not f.has(v,"魔免"): shift(f,v,p.move_toward(h.pos,50+50*n),time)
		"A14O":
			if h.mp>10:
				var path := {"dir":o.dir,"n":n,"left":h.pos.distance_to(p),"length":0.0,"seen":[]}
				f.buff(h,"无敌",0.06)
				f.after(0.04,func(g): ball_step(g,path))
		"A1EA":
			f.state.shield = 2+n
			f.state.charges = 2+n
			f.buff(h,"折光",17)
		"A0RV":
			f.state.hidden_at = h.pos
			f.buff(h,"隐身",99999)
		"A0RP":
			var trap := ward(f,"灵能陷阱",p,100,0,99999)
			trap.placed = f.clock
			trap.kind = "地雷"
			f.buff(trap,"隐身",99999)
			f.state.traps.append(trap)
			if f.state.traps.size()>2+3*n: f.state.traps.pop_front().hp = 0
		"A0RQ":
			var list: Array = f.state.traps
			list.sort_custom(func(a,b): return p.distance_to(a.pos)<p.distance_to(b.pos))
			var trap: Dictionary = list.pop_front()
			trap.hp = 0
			f.fx("ring",trap.pos,trap.pos,375,DARK)
			var amount := minf(0.5,0.3+0.05*floorf(f.clock-trap.placed))
			for u in f.around(trap.pos,375): slow(f,u,name,5,amount)
		"A0S9":
			f.state.orb = {"start":f.clock,"dir":o.dir,"origin":o.origin}
			walk_line(f,h.pos,o.dir,1800,200,600,ICE,func(g,u,_pt): g.hit(u,70*n,name))
			f.after(3,func(g):
				g.state.erase("orb")
				g.refresh_commands()
			)
		"A0SA":
			var orb_data: Dictionary = f.state.orb
			h.pos = orb_data.origin+orb_data.dir*600*(f.clock-orb_data.start)
			f.state.erase("orb")
		"A0SC":
			f.area(h.pos,400,70*n,name,0,0,DARK)
			for enemy in f.around(h.pos,400): f.disable(enemy,0.75*n,"沉默")
		"A0SB":
			var time: float = [0.75,1.5,2.25,3.25][n-1]
			hold(f,h,"无敌",time)
			f.state.channel_until = f.clock+time
		"A0S8":
			var time := 8 if f.scepter else 6
			f.fx("zone",p,p,600,DARK,time)
			for t in heroes(f,p,375):
				f.hit(t,50+50*n,name)
				f.disable(t,0.5,"眩晕",f.scepter)
				if f.has(t,"魔免") and not f.scepter: continue
				f.buff(t,name,time)
				f.every(20*time,0.05,func(g):
					if g.has(t,name) and p.distance_to(t.pos)>600:
						t.buffs.erase(name)
						g.hit(t,50+50*n+100*int(g.scepter),"梦境破裂")
						g.disable(t,0.75+0.75*n+(n-1)*0.75*int(g.scepter),"眩晕",g.scepter)
				)
		"A2H3":
			var enemies: Array = f.around(h.pos,400)
			for i in mini(2,enemies.size()):
				var foe := random_unit(f,enemies)
				enemies.erase(foe)
				var time: int = [1,2,2,3][n-1]
				f.disable(foe,time,"缠绕")
				dot(f,foe,time,1,[80,60,120,100][n-1],name)
		"A2H0":
			var targets: Array = f.around(p,150+100*n)
			f.buff(h,"无敌",0.2*targets.size())
			for i in targets.size():
				var t: Dictionary = targets[i]
				f.after(i*0.2,func(g):
					if g.alive(t):
						h.pos = t.pos+Vector2(0,-90)
						if not t.player: g.buff(h,"无影拳",0.05,{"attack":-0.5})
						g.strike(h,t,20*n if t.player else 0)
				)
			f.after(0.2*targets.size(),func(_g): h.pos = o.origin)
		"A2HS":
			var time := 4+4*n
			f.buff(h,name,time)
			f.state.flame = 150*n-100
			f.every(2*time,0.5,func(g):
				if h.buffs.has(name): g.area(h.pos,400,10+5*n,name,0,0,FIRE)
			)
		"A2JK":
			consume_charge(f,o.skill,3,35)
			var spark := ward(f,"火之余烬",h.pos,1,0,45)
			spark.kind = "幻象"
			spark.code = f.code
			f.buff(spark,"无敌",45)
			shift(f,spark,p,h.pos.distance_to(p)/(2.5*f.speed(h)))
			f.state.sparks.append(spark)
		"A2JL":
			var list: Array = f.state.sparks
			list.sort_custom(func(a,b): return p.distance_to(a.pos)>p.distance_to(b.pos))
			for u in list:
				f.fx("wave",h.pos,u.pos,110,FIRE)
				h.pos = u.pos
				f.area(u.pos,450,50+50*n,name,0,0,FIRE)
				u.hp = 0
			list.clear()
		"A2TH":
			consume_charge(f,o.skill,6,30)
			var stone := ward(f,"残岩",p,1,0,120)
			stone.kind = "残岩"
			f.buff(stone,"无敌",120)
			f.state.rocks.append(stone)
		"A2UU","A2QI":
			var push: bool = o.id=="A2UU"
			var stone := rock(f,h.pos if push else p,170 if push else 225)
			var target: Dictionary = stone if not stone.is_empty() else (v if push else f.nearest(p,0,200,[h]))
			if target.is_empty(): return
			var from: Vector2 = target.pos
			var goal: Vector2 = from+o.dir*(2000 if not stone.is_empty() else 500) if push else h.pos
			var length := from.distance_to(goal)
			var speed := 1200 if push else 1000
			if push and target.team==1 and stone.is_empty(): f.hit(target,125,name)
			shift(f,target,goal,length/speed)
			walk_line(f,from,from.direction_to(goal),maxf(1,length),180,speed,NATURE,func(g,u,_a):
				if u==target: return
				if push:
					g.hit(u,125,name)
					if not stone.is_empty(): g.disable(u,0.25+0.5*n)
				else:
					g.disable(u,2+0.5*n,"沉默")
					if not stone.is_empty(): g.hit(u,75*n-25,name)
			)
		"A2TJ":
			f.after(0.6,func(g): roll_step(g,{"dir":o.dir,"left":800.0,"seen":[],"fast":false}))
		"A2TI":
			for u in f.around(h.pos,180): magnet(f,u)
		"A2S9":
			f.disable(v,3,"冻结")
			f.buff(v,"无敌",3)
			f.state.rocks.append(v)
			f.after(3,func(g):
				g.state.rocks.erase(v)
				g.area(v.pos,300,300,name,0,0,NATURE)
			)
		"A14L":
			for t in heroes(f,p,350): curse(f,t,n)
		"A0LZ","A0OI":
			var amount: float = h.base.int*(0.1+0.2*n) if o.id=="A0LZ" else h.mp*(0.05+0.01*n)
			if o.id=="A0OI" and (v.kind=="幻象" or not v.player): amount += 100*n
			orb(f,v)
			projectile(f,h.pos,v,1000,DARK,func(g,t):
				if not g.has(t,"魔免"): g.hit(t,amount,name,2)
			)
		"A2NT":
			f.buff(v,name,5.1)
			f.after(5,func(g):
				if g.has(v,name): last_word(g,v,true)
			)
		"A0L3":
			for t in f.around(h.pos,99999):
				f.disable(t,3+n,"沉默",true)
				if f.scepter: curse(f,t,f.ranks[0])
		"A0OJ":
			f.disable(v,n,"禁锢")
			if v.team==1 and v.player and not f.has(v,"魔免"):
				var delta := mini(1+3*n,v.base.int-1)
				attribute(h,"int",delta)
				attribute(v,"int",-delta)
				f.after(50,func(_g):
					attribute(v,"int",delta)
					attribute(h,"int",-delta)
				)
		"A0OK":
			f.fx("ring",p,p,275+100*n,DARK)
			for t in heroes(f,p,275+100*n):
				var gap: int = h.base.int-t.base.int
				if gap<=0: continue
				f.hit(t,gap*(7+n+int(f.scepter)),name)
				if gap<20*n-10 or f.scepter: t.mp *= 0.25
		"A0MT": timed_area(f,p,0.9,400,name,25+75*n,0,NATURE)
		"A2TD":
			var factor := 0.5 if v.team==1 else 0.25
			if not f.has(v,"魔免"):
				f.buff(v,"虚无",1.5+0.5*n,{"move":-factor,"magic_amp":factor})
				f.disable(v,1.5+0.5*n,"缴械")
		"A09D":
			f.state.ward = ward(f,name,h.pos+Vector2(50,65),4,0,30)
			f.state.ward.hits_only = true
		"A0CC":
			var amount := (20+10*n)*(1.5 if f.scepter else 1.0)
			channel(f,10,40,0.25,func(g):
				if not g.alive(v) or h.pos.distance_to(v.pos)>(1150 if g.scepter else 1100):
					g.stop()
					return
				g.fx("bolt",v.pos,h.pos,15,NATURE,0.27)
				if v.team==1:
					var dealt: float = g.hit(v,amount,name)
					g.heal(h,dealt,h.hp>=h.max_hp-0.01)
				else:
					g.heal(v,g.hit(h,amount,name))
			)


func attack(f,source:Dictionary,v:Dictionary,value:float) -> float:
	if f.code!="E01Y" or source!=f.hero: return value
	if f.has(source,"折光") and f.state.charges>0:
		f.state.charges -= 1
		value += 20*f.ranks[0]
	if f.has(source,"隐身"):
		source.buffs.erase("隐身")
		value += 50*f.ranks[1]
		f.buff(v,"隐匿",10,{"armor":-2*f.ranks[1]})
	return value


func landed(f,source:Dictionary,v:Dictionary,amount:float) -> void:
	if source!=f.hero: return
	if f.code=="H00S" and f.has(source,"超负荷"):
		source.buffs.erase("超负荷")
		f.area(v.pos,275,10+20*f.ranks[2],"超负荷",0,0,ICE)
		for u in f.around(v.pos,275): slow(f,u,"超负荷",0.6,0.8,80)
	if f.code=="E01Y" and f.ranks[2]:
		var end: Vector2 = v.pos+source.pos.direction_to(v.pos)*(550+40*f.ranks[2])
		f.fx("wave",v.pos,end,65,DARK,0.3)
		for u in f.around(v.pos,800):
			if u!=v and u.pos.distance_to(Geometry2D.get_closest_point_to_segment(u.pos,v.pos,end))<70:
				f.hit(u,amount,"灵能之刃",2)


func incoming(f,v:Dictionary,value:float,_source:Dictionary,kind:int) -> float:
	if v.get("hits_only",false): return 1.0
	if v!=f.hero: return value
	if f.has(v,"折光") and value>5 and f.state.shield>0:
		f.state.shield -= 1
		return 0.0
	if f.has(v,"火焰壁垒") and kind==0:
		var used: float = minf(value,f.state.flame)
		f.state.flame -= used
		if f.state.flame<=0: v.buffs.erase("火焰壁垒")
		return value-used
	return value


func enemy_spell(f,v:Dictionary,cost:float) -> void:
	if f.code=="N01A":
		v.buffs.erase("静默诅咒")
		if f.has(v,"遗言"): last_word(f,v,false)
	elif f.code=="H00H" and f.alive(f.state.get("ward",{})):
		if f.state.ward.pos.distance_to(v.pos)<=1600: f.hit(v,cost*(0.75+0.25*f.ranks[2]),"魔力反噬")


func death(f,v:Dictionary,source:Dictionary) -> void:
	if f.code=="N01A" and v.team==1 and v.player and (source==f.hero or f.hero.pos.distance_to(v.pos)<900):
		var amount := mini(2,v.base.int-1)
		attribute(v,"int",-amount)
		attribute(f.hero,"int",amount)
