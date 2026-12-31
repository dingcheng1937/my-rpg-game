extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	match f.code:
		"Hblm":
			if f.scepter and f.ranks[3]: f.buff(f.hero,"灵魂形态",99999)
		"H00K": f.state.mines = []
		"O016": f.state.flames = []


func allow(f,o: Dictionary) -> bool:
	if o.id=="A1NH" and not o.victim.player: return f.fail("选择一名敌方英雄")
	if o.id=="A10U" and o.victim==f.hero: return f.fail("群体模式下选择一名友军")
	if o.id=="A2E3":
		if o.automatic:
			# When no point was chosen, prefer a chain that crosses the target.
			var offset := INF
			for tree in f.state.trees:
				if f.hero.pos.distance_to(tree)>o.reach or tree==f.hero.pos: continue
				var near := Geometry2D.get_closest_point_to_segment(f.dummy.pos,f.hero.pos,tree)
				var d: float = f.dummy.pos.distance_to(near)
				if d<offset:
					offset = d
					o.point = tree
		var dir: Vector2 = f.hero.pos.direction_to(o.point)
		var end: Vector2 = f.hero.pos+dir*o.reach
		var best := INF
		for tree in f.state.trees:
			var near := Geometry2D.get_closest_point_to_segment(tree,f.hero.pos,end)
			var d: float = f.hero.pos.distance_to(tree)
			if d<best and near.distance_to(tree)<=90:
				best = d
				o.point = tree
		if is_inf(best): return f.fail("请朝一棵树发射锯链")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	match f.code:
		"H00K":
			for mine in f.state.mines.duplicate():
				if not f.alive(mine):
					f.state.mines.erase(mine)
					continue
				if f.clock<mine.armed or mine.mode==3: continue
				var range0 := 200 if mine.mode==0 else 400
				if f.around(mine.pos,range0).is_empty(): continue
				if mine.mode==0:
					mine.hp = 0
					f.fx("ring",mine.pos,mine.pos,440,FIRE)
					for v in f.around(mine.pos,440):
						var power: float = (225+75*mine.power)*(1.0 if v.pos.distance_to(mine.pos)<=225 else 0.5)
						f.hit(v,power,"地雷",1,mine)
				else:
					mine.armed = INF
					f.fx("warn",mine.pos,mine.pos,450,ICE,1.5)
					f.after(1.5,func(g):
						if not g.alive(mine): return
						mine.hp = 0
						g.area(mine.pos,450,0,"麻痹陷阱",0,2+mine.power*0.5,ICE)
					)
		"E02I":
			var sigil: Dictionary = f.state.get("sigil",{})
			if f.alive(sigil):
				var n: int = f.ranks[2]
				for u in f.around(sigil.pos,600):
					slow(f,u,"冰封魔印",0.3,0.05+0.05*n,20+10*n)
		"E032":
			for key in ["A2E5","A2YO"]:
				if not f.state.has(key): continue
				var blade: Dictionary = f.state[key]
				if f.clock<blade.next: continue
				var cost: float = (15+5*f.ranks[3])*0.5
				if h.mp<cost or h.pos.distance_to(blade.at)>2000 or not f.alive(h):
					retract(f,key)
					continue
				drain(h,cost)
				blade.next += 0.5
				f.fx("ring",blade.at,blade.at,200,GOLD,0.5)
				for u in f.around(blade.at,200):
					f.hit(u,12.5*(1+f.ranks[3]),"锯齿飞轮",2)
					slow(f,u,"飞轮减速",0.55,0.05*floorf(20.0*(1-u.hp/u.max_hp)))
		"O016":
			var victim: Dictionary = f.state.get("lasso",{})
			if f.has(victim,"燃烧枷锁") and f.alive(h):
				if victim.pos.distance_to(h.pos)>400:
					victim.buffs.erase("眩晕")
					victim.buffs.erase("燃烧枷锁")
				else:
					if victim.pos.distance_to(h.pos)>120: victim.pos = h.pos+h.pos.direction_to(victim.pos)*120
					f.fx("bolt",h.pos,victim.pos,12,FIRE,0.15)
			if f.has(h,"火焰飞行"):
				f.state.flames.append({"at":h.pos,"end":f.clock+2.5})
				f.fx("ring",h.pos,h.pos,170,FIRE,1.3)
			var seen := []
			for flame in f.state.flames.duplicate():
				if f.clock>flame.end:
					f.state.flames.erase(flame)
					continue
				if f.ticks%30!=0: continue
				for u in f.around(flame.at,170):
					if u in seen: continue
					seen.append(u)
					f.hit(u,10*f.ranks[2],"火焰飞行")


static func beam(f) -> void:
	if not f.state.has("beam"): return
	var b: Dictionary = f.state.beam
	var energy := clampi(floori((f.clock-b.start)*2+0.001),1,2+2*b.n)
	var end: Vector2 = b.at+b.dir*1550
	f.state.erase("beam")
	f.state.channel_until = 0
	f.refresh_commands()
	f.fx("wave",b.at,end,335,GOLD,1550.0/1050)
	for u in f.around(b.at,1925,-1):
		var pos := Geometry2D.get_closest_point_to_segment(u.pos,b.at,end)
		if pos.distance_to(u.pos)>375: continue
		f.after(pos.distance_to(b.at)/1050,func(g):
			if u.team==1: g.hit(u,energy*50,"启明")
			elif g.scepter and not g.is_night(): g.heal(u,energy*37.5)
		)


static func place(f,o:Dictionary) -> void:
	var n: int = o.rank
	var mode: int = o.slot
	var life: int = [99999,360,0,600][mode]
	var mine := ward(f,o.name,o.point,1,0,life)
	mine.armed = f.clock+(2.0 if mode==1 else 1.0)
	mine.power = n
	mine.mode = mode
	mine.kind = "地雷"
	f.buff(mine,"隐身",life)
	f.state.mines.append(mine)
	var live := []
	for item in f.state.mines:
		if f.alive(item) and item.mode==0: live.append(item)
	if live.size()>20: live[0].hp = 0


static func burst(f,target:Dictionary) -> void:
	var n: int = f.ranks[1]
	var ratio := minf(1,(f.clock-f.state.brew)/5.0)
	var power := (80+70*n)*ratio
	var time := (1+0.75*n)*ratio
	f.state.erase("brew")
	f.hero.buffs.erase("酿制")
	f.refresh_commands()
	if target==f.hero:
		f.hit(target,power,"酿制爆炸",1)
		f.disable(target,time)
		f.area(target.pos,175,power,"不稳定化合物",1,time,FIRE)
	else:
		projectile(f,f.hero.pos,target,900,FIRE,func(g,u): g.area(u.pos,175,power,"不稳定化合物",1,time,FIRE))


static func snow(f) -> void:
	if not f.state.has("ball"): return
	var data: Dictionary = f.state.ball
	var v: Dictionary = data.v
	var n: int = f.ranks[1]
	f.state.erase("ball")
	f.refresh_commands()
	var from: Vector2 = f.hero.pos
	var captured: Array = data.riders
	var time: float = from.distance_to(v.pos)/(f.speed(f.hero)*2+40*captured.size())
	for rider in captured:
		rider.buffs.erase("雪球")
		f.buff(rider,"无敌",time)
		shift(f,rider,v.pos,time)
	walk_line(f,from,from.direction_to(v.pos),maxf(1,from.distance_to(v.pos)),225,from.distance_to(v.pos)/maxf(time,0.01)+1,ICE,func(g,u,_p):
		g.hit(u,40+40*n+(captured.size()-1)*(10+10*n),"雪球")
		g.disable(u,0.25+0.25*n)
	)


static func sun(f,n:int,friend:Dictionary) -> void:
	var h: Dictionary = f.hero
	f.state.erase("dive")
	f.state.erase("ray")
	f.state.erase("fires")
	f.state.egg = 2+3*n
	f.disable(h,6,"冻结",true)
	f.buff(h,"超新星",6)
	if h!=friend:
		friend.pos = h.pos
		f.buff(friend,"无敌",6)
		f.disable(friend,6,"冻结",true)
	f.fx("warn",h.pos,h.pos,1000,FIRE,6)
	f.every(6,1,func(g):
		if not g.alive(h): return
		g.area(h.pos,1000,40+20*n,"超新星",0,0,FIRE)
	)
	f.after(6,func(g):
		if not g.alive(h): return
		g.state.erase("egg")
		h.hp = h.max_hp
		h.mp = h.max_mp
		if h!=friend:
			friend.hp = friend.max_hp
			friend.mp = friend.max_mp
			friend.pos += Vector2(120,0)
		for id in ["A1RJ","A1YX","A1YY"]: reset_cooldown(g,id)
		for u in g.around(h.pos,1000): g.disable(u,1+0.5*n,"眩晕",true)
		g.note("超新星 · 重生",GOLD)
	)


static func cut(f,from:Vector2,to:Vector2,n:int) -> void:
	var length := from.distance_to(to)
	var dir := from.direction_to(to)
	f.fx("wave",from,to,55,GOLD,length/900)
	for tree in f.state.trees.duplicate():
		if tree.distance_to(Geometry2D.get_closest_point_to_segment(tree,from,to))<175: fell_tree(f,tree)
	walk_line(f,from,dir,maxf(1,length),200,900,GOLD,func(g,u,_a):
		g.hit(u,60+40*n,"飞轮切割",2)
	)


static func retract(f,key:String) -> void:
	var blade: Dictionary = f.state[key]
	f.state.erase(key)
	cut(f,blade.at,f.hero.pos,f.ranks[3])
	if not f.state.has("A2E5") and not f.state.has("A2YO"): f.hero.buffs.erase("缴械")
	f.refresh_commands()


static func follow_up(s:Dictionary,id:String,label:String,target:="self",reach:=0) -> void:
	s.id = id
	s.label = label
	s.cost = 0
	s.cd = 0
	s.target = target
	s.reach = reach
	s.point = 0



func commands(f,s: Array) -> void:
	match f.code:
		"Hblm":
			setup(s,"guas",[
				"每秒积累 100 伤害，蓄力上限 2 至 5 秒。再按一次提前释放。",
				"移动每 100 距离消耗最大魔法的 5%，耗尽后眩晕。",
				"立即为友军或自身恢复 75 至 300 魔法。",
				"灵魂形态持续 40 秒，可在蓄力时自由行动，获得召回和致盲。神杖永久生效。"])
		"Ntin":
			setup(s,"usgs",[
				"纯粹伤害并令目标攻击全部落空，英雄致盲三秒。神杖增加射程。",
				"自动追踪附近最多两名敌方英雄，神杖增至四名。",
				"召唤一波机器人，碰到敌人后爆炸。",
				"持续施法 3 至 1 秒后刷新其他技能的冷却。移动、控制或停止会打断。"])
		"H00K":
			setup(s,"gggg",[
				"地雷自动感应敌人，近处承受全伤，边缘减半。最多同时放置 20 颗。",
				"在目标位置放置麻痹陷阱，触发后范围眩晕。",
				"冲到指定点自爆，造成近距离高额物理伤害，自身死亡。",
				"放置可手动引爆的炸弹，按集中引爆选取范围内的炸弹。神杖增加伤害。"])
		"N01I":
			setup(s,"gsss",[
				"酸雾持续 16 秒，造成物理伤害并降低护甲。",
				"开始酿制，再按一次扔出。蓄力越久伤害和眩晕越强，超时会炸伤自己。",
				"连续击杀小兵获得递增的赏金，超过 30 秒从头计算。",
				"狂暴 25 秒，提高移动和回复，基础攻击间隔降到 1.4 至 1.0 秒。"])
		"E02I":
			setup(s,"guss",[
				"寒冰冲击路径敌人，抵达指定位置后形成阻挡移动的冰墙。",
				"蓄力期间再按一次可提前滚出，沿途伤害并眩晕，身边队友可以上车。",
				"召唤魔印，使周围 600 范围敌人降低移速和攻速。",
				"进行一次 3.5 倍重击，击飞敌人并在落地后减速。"])
		"E02F":
			setup(s,"gsgs",[
				"消耗当前生命 15%，沿弧线飞行并灼烧敌人，按原键提前停止。",
				"消耗当前生命 20%，再按该键朝目标投掷四枚精灵，持续灼烧并降低攻速。",
				"射出六秒光束，按生命上限伤害敌人并治疗友军，每秒消耗约 6% 当前生命。",
				"变为太阳灼烧敌人，坚持六秒后满状态重生并眩晕周围敌人。可开反击测试破蛋。"])
		"E032":
			setup(s,"sgsg",[
				"伐倒身边树木时伤害变为纯粹，命中英雄后降低主属性 7 秒。",
				"钩住射线上的第一棵树，沿路造成纯粹伤害。",
				"每次受普攻增加 1 点护甲与回复，持续 16 秒。",
				"发射飞轮，途经和收回时均可造成伤害。在场时持续耗蓝并缴械自身。"])
		"O016":
			setup(s,"ggsu",[
				"向区域泼油，降低移动速度，后续伤害附加燃油加成，最多十层。",
				"投掷燃烧弹，落点爆炸并击退。",
				"进入飞行并焚烧经过的路径，持续 18 秒。",
				"拖拽敌人随自己移动，持续 3 至 4 秒。"])
	match f.code:
		"Hblm":
			var r: int = s[3].rank
			s[3].cost = 100
			s[3].cd = 90-10*r
			if f.scepter: s[3].passive = true
			if f.state.has("beam"): follow_up(s[0],"A121","释放启明")
			if f.has(f.hero,"灵魂形态"):
				f.extra("A10U","召回","R",r,100,15,99999)
				s[-1].target = "ally"
				s[-1].tip = "召回选中的友军，受到敌人伤害时会被打断。"
				f.extra("A10V","致盲之光","B",r,50,20,900)
				s[-1].target = "ground"
				s[-1].tip = "击退目标点周围敌人，并造成 80% 丢失。"
		"Ntin":
			if f.scepter: s[0].reach = 1100
		"H00K":
			s[2].reach = 100
			s[3].point = 1.5
			if f.scepter: s[3].reach = 700
			if s[3].rank:
				f.extra("A1WF","集中引爆","F",s[3].rank,0,1,99999)
				s[-1].target = "ground"
				s[-1].tip = "引爆选定落点 700 范围内的遥控炸弹。"
		"N01I":
			if f.state.has("brew"): follow_up(s[1],"A1NH","投掷化合物","unit",775)
		"E02I":
			if f.state.has("ball"): follow_up(s[1],"A2XK","放出雪球")
			s[3].target = "unit"
			s[3].reach = f.hero.base.reach
		"E02F":
			if f.state.has("dive"): follow_up(s[0],"A20N","停止冲击")
			if f.state.has("fires"): follow_up(s[1],"fire","投掷精灵 ×%d" % f.state.fires,"ground",1200)
			if f.state.has("ray"): follow_up(s[2],"A1Z3","停止灼烧")
			if f.scepter:
				s[3].reach = 700
				s[3].target = "ally"
		"E032":
			if f.state.has("A2E5"): follow_up(s[3],"A2FX","收回飞轮")
			if f.scepter and s[3].rank:
				var n: int = s[3].rank
				f.extra("A2YO","第二飞轮","F",n,50+50*n,8,1200)
				s[-1].target = "ground"
				s[-1].tip = "额外一枚独立收放的飞轮，分别消耗魔法。"
				if f.state.has("A2YO"): follow_up(s[-1],"A2E6","收回副轮")

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A085":
			var extra: bool = f.has(h,"灵魂形态")
			if not extra:
				f.state.channel_number = f.state.get("channel_number",0)+1
				f.state.channel_until = f.clock+1+n
			var token: int = f.state.get("channel_number",0)
			f.state.beam = {"n":n,"start":f.clock,"at":h.pos,"dir":o.dir}
			f.buff(h,"启明",n+1)
			for i in range(1,21+20*n):
				f.after(i*0.05,func(g):
					if not g.state.has("beam"): return
					if not extra and (not g.alive(h) or g.disabled(h)):
						g.state.erase("beam")
						g.refresh_commands()
						return
					if i==20+20*n or (not extra and g.state.channel_number!=token):
						h.buffs.erase("启明")
						beam(g)
				)
		"A121":
			h.buffs.erase("启明")
			beam(f)
		"A10X":
			var last := [v.pos]
			f.buff(v,name,4+n)
			f.every(40+10*n,0.1,func(g):
				if not g.has(v,name): return
				var dist: float = last[0].distance_to(v.pos)
				drain(v,dist*v.max_mp*0.0005)
				last[0] = v.pos
				if v.mp<=0:
					v.buffs.erase(name)
					g.disable(v,1+0.5*n)
			)
		"A112": f.heal(v,75*n,true)
		"A2XQ":
			f.buff(h,name,40)
			f.after(40,func(g): g.refresh_commands())
		"A10U":
			f.buff(v,name,6-n+0.1)
			f.after(6-n,func(g):
				if g.has(v,name) and g.alive(h): v.pos = h.pos+Vector2(0,80)
			)
		"A10V":
			f.fx("ring",p,p,650,GOLD)
			for t in f.around(p,650):
				if f.has(t,"魔免"): continue
				f.buff(t,name,3+n,{"miss":0.8})
				shift(f,t,t.pos+p.direction_to(t.pos)*400,0.4)
		"A049":
			if not f.has(v,"魔免"):
				f.blast(v,80*n,name,2,0,0,BLOOD)
				f.buff(v,"致盲",3 if v.player else 6,{"miss":1})
		"A05E":
			var pool := heroes(f,h.pos,2500)
			pool.sort_custom(func(a,b): return a.pos.distance_to(h.pos)<b.pos.distance_to(h.pos))
			for target in pool.slice(0,4 if f.scepter else 2):
				f.blast(target,50+75*n,name,0,0,900,FIRE)
		"A0BQ":
			var side: Vector2 = o.dir.orthogonal()
			f.every(144,1.0/24,func(g):
				var from: Vector2 = p-o.dir*800+side*g.random.randf_range(-800,800)
				var end: Vector2 = from+o.dir*1600
				g.fx("shot",from,end,18,GOLD,2)
				var targets: Array = g.around(p,1250)
				targets.sort_custom(func(a,b): return from.distance_to(a.pos)<from.distance_to(b.pos))
				for u in targets:
					var near := Geometry2D.get_closest_point_to_segment(u.pos,from,end)
					if u.pos.distance_to(near)>80: continue
					g.after(near.distance_to(from)/800,func(b):
						if u.pos.distance_to(near)<100: b.area(u.pos,150,8+8*n,name,0,0,FIRE)
					)
					break
			)
		"A065":
			var time := 4-n
			channel(f,time,1,time,func(g):
				for i in 3: reset_cooldown(g,g.casts[i].id)
				g.note("再装填完成",GOLD)
			)
		"A05J","A06H","A0AK": place(f,o)
		"A06B":
			f.fx("ring",h.pos,h.pos,500,FIRE)
			for t in f.around(h.pos,500):
				var power: int = [500,650,850,1150][n-1]
				f.hit(t,power*(1 if t.pos.distance_to(h.pos)<200 else 0.5),name,1)
			f.hit(h,h.hp,name,3)
		"A1WF":
			var count := 0
			for mine in f.state.mines:
				if mine.mode==3 and f.alive(mine) and p.distance_to(mine.pos)<700:
					f.area(mine.pos,425,150+150*n+150*int(f.scepter),"遥控炸弹",0,0,FIRE)
					mine.hp = 0
					count += 1
			f.note("已引爆 %d 枚" % count,GOLD)
		"A0IL":
			f.fx("zone",p,p,625,NATURE,16)
			f.every(16,1,func(g):
				for t in g.around(p,625):
					g.buff(t,name,1.5,{"armor":-3-n})
					g.hit(t,8+4*n,name,1)
			,0)
		"A1NI":
			f.state.brew = f.clock
			f.buff(h,"酿制",5.5)
			f.after(5.5,func(g):
				if g.state.has("brew"): burst(g,h)
			)
		"A1NH": burst(f,v)
		"ANcr":
			var old: float = h.base.bat
			h.base.bat = 1.6-0.2*n
			f.buff(h,name,25,{"regen":25+25*n,"mana":3+3*n,"speed":20+10*n})
			f.after(25,func(_g): h.base.bat = old)
		"A1YO":
			var side: Vector2 = o.dir.orthogonal()*220
			f.line(o,o.origin.distance_to(p),160,70*n,1200,name,0,0,ICE)
			f.after(o.origin.distance_to(p)/1200,func(g):
				g.state.wall = {"a":p-side,"b":p+side,"expires":g.clock+7}
				g.fx("strip",p-side,p+side,40,ICE,7)
			)
		"A1S7":
			var party := heroes(f,h.pos,400,0)
			f.state.ball = {"riders":party,"v":v}
			for rider in party:
				f.buff(rider,"雪球",4)
				f.buff(rider,"无敌",4)
			f.after(4,func(g): snow(g))
		"A2XK": snow(f)
		"A1YR":
			var sigil := ward(f,name,h.pos+Vector2(0,95),220,0,30)
			f.state.sigil = sigil
			f.fx("zone",sigil.pos,sigil.pos,600,ICE,30)
		"A1YQ":
			f.buff(h,name,0.1)
			orb(f,v)
			f.disable(v,1,"眩晕",true)
			f.after(1,func(g): slow(g,v,name,n+1,0.4))
		"A1RJ":
			h.hp *= 0.85
			f.state.dive = true
			var seen := []
			for i in range(1,61):
				f.after(i/30.0,func(g):
					if not g.state.has("dive"): return
					var angle := TAU*i/60
					h.pos = o.origin+o.dir*700*(1-cos(angle))+o.dir.orthogonal()*250*sin(angle)
					g.fx("ring",h.pos,h.pos,70,FIRE,0.25)
					for t in g.around(h.pos,200):
						if t in seen: continue
						seen.append(t)
						slow(g,t,name,4,0.25)
						dot(g,t,4,1,20*n-10,name)
					if i==60:
						g.state.erase("dive")
						g.refresh_commands()
				)
		"A20N": f.state.erase("dive")
		"A1YX":
			h.hp *= 0.8
			f.state.fires = 4
			f.after(16,func(g):
				g.state.erase("fires")
				g.refresh_commands()
			)
		"fire":
			f.state.fires -= 1
			if f.state.fires==0: f.state.erase("fires")
			var time: float = h.pos.distance_to(p)/900
			f.fx("shot",h.pos,p,24,FIRE,time)
			f.after(time,func(g):
				for t in g.around(p,175):
					slow(g,t,"烈火精灵",4,0,60+20*n)
					t.burning_at = g.clock
					var token: float = g.clock
					g.every(4,1,func(b):
						if token==t.burning_at: b.hit(t,20*n-10,"烈火精灵")
					)
			)
		"A1YY":
			f.state.ray = true
			for i in range(1,31):
				f.after(0.2*i,func(g):
					if not g.state.has("ray"): return
					if g.disabled(h) or not g.alive(h):
						g.state.erase("ray")
						g.refresh_commands()
						return
					h.hp *= 0.988
					var end: Vector2 = h.pos+o.dir*1300
					g.fx("strip",h.pos,end,75,FIRE,0.2)
					for t in g.around(h.pos,1425,-1):
						if t==h or t.pos.distance_to(Geometry2D.get_closest_point_to_segment(t.pos,h.pos,end))>130: continue
						var power: float = (10+5*n+t.max_hp*0.01*n)*(1.0+i/30.0)/5.0
						if t.team==0: g.heal(t,power*0.5)
						else: g.hit(t,power,name,2)
					if i==30:
						g.state.erase("ray")
						g.refresh_commands()
				)
		"A1Z3": f.state.erase("ray")
		"A1RK": sun(f,n,v if f.scepter else h)
		"A2FK":
			var pure := false
			for tree in f.state.trees.duplicate():
				if tree.distance_to(h.pos)<=300:
					fell_tree(f,tree)
					pure = true
			f.area(h.pos,300,50+50*n,name,2 if pure else 0,0,GOLD)
			for u in heroes(f,h.pos,300):
				var amount := floori(u.base[u.attribute]*0.15)
				attribute(u,u.attribute,-amount)
				f.buff(u,name,7)
				f.after(7,func(_g): attribute(u,u.attribute,amount))
		"A2E3":
			var length: float = h.pos.distance_to(p)
			f.fx("wave",h.pos,p,20,GOLD,length/2300)
			f.after(length/2300,func(g):
				if p not in g.state.trees: return
				fell_tree(g,p)
				shift(g,h,p,length/1600)
				g.line(o,length,225,60+40*n,1600,name,2,0,GOLD)
			)
		"A2E5","A2YO":
			cut(f,h.pos,p,n)
			f.state[o.id] = {"at":p,"next":f.clock+0.5+h.pos.distance_to(p)/900}
			f.buff(h,"缴械",99999)
		"A2FX": retract(f,"A2E5")
		"A2E6": retract(f,"A2YO")
		"A1EL":
			f.fx("ring",p,p,375,FIRE)
			for u in f.around(p,375):
				if f.has(u,"魔免"): continue
				var k := mini(10,int(f.stat(u,"oil"))+1)
				f.buff(u,name,8,{"oil":k,"move":-k*(0.01+0.02*n)})
		"A19V":
			var time: float = h.pos.distance_to(p)/1200
			f.fx("shot",h.pos,p,25,FIRE,time)
			f.after(time,func(g):
				g.area(p,375,75*n,name,0,0.5,FIRE)
				for u in g.around(p,375):
					if g.has(u,"魔免"): continue
					var dir: Vector2 = o.dir if p==u.pos else p.direction_to(u.pos)
					shift(g,u,p+dir*400,0.5)
			)
		"A19Z": f.buff(h,name,18)
		"A19O":
			f.state.lasso = v
			f.disable(v,2.5+0.5*n,"眩晕",true)
			f.buff(v,name,2.5+0.5*n)
			f.buff(h,"缴械",2.5+0.5*n)


func attack(f,source:Dictionary,_v:Dictionary,value:float) -> float:
	return value*3.5 if f.has(source,"海象神拳") else value


func incoming(f,v:Dictionary,value:float,source:Dictionary,kind:int) -> float:
	if f.code=="E02F" and f.state.has("egg") and v==f.hero:
		if source.player and kind==1 and source.team==1:
			f.state.egg -= 1
			f.floating(v,"余 %d 击" % f.state.egg,GOLD)
			if f.state.egg<=0:
				f.state.erase("egg")
				return f.hero.hp
		return 0.0
	return value


func landed(f,source:Dictionary,v:Dictionary,_amount:float) -> void:
	if f.code=="E032" and v==f.hero and source.team==1 and f.ranks[2]:
		f.state.armor = f.state.get("armor",0)+1
		var count := mini(4*f.ranks[2],f.state.armor)
		f.buff(v,"活性护甲",16,{"armor":count,"regen":count})
		f.after(16,func(g):
			g.state.armor -= 1
			var left := mini(4*g.ranks[2],g.state.armor)
			if left: g.buff(v,"活性护甲",16,{"armor":left,"regen":left})
			else: v.buffs.erase("活性护甲")
		)


func hit(f,v:Dictionary,_amount:float,source:Dictionary,_kind:int,label:String) -> void:
	if f.code=="Hblm" and source.team==1: v.buffs.erase("召回")
	if f.code=="O016" and source==f.hero and f.stat(v,"oil")>0 and label!="燃油":
		f.hit(v,(5+5*f.ranks[0])*f.stat(v,"oil")*(1.0 if v.player else 0.5),"燃油")


func death(f,v:Dictionary,_source:Dictionary) -> void:
	if f.code=="N01I" and v.team==1 and not v.player and f.ranks[2]:
		var n: int = f.ranks[2]
		var previous: int = f.state.get("bonus",0) if f.has(f.hero,"地精的贪婪") else 0
		var gold := mini(4+8*n,4+2*n+3*previous)
		f.state.bonus = previous+1
		f.buff(f.hero,"地精的贪婪",30)
		f.state.gold = f.state.get("gold",0)+gold
		f.note("贪婪额外获得 %d 金币" % gold,GOLD)
