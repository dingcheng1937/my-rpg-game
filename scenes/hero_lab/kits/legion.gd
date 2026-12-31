extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	match f.code:
		"UC42","Uktl":
			if creep(f,1,f.dummy.pos).is_empty(): bench_creep(f,1)
		"E01C": f.state.bonds = []
		"U006":
			f.state.webs = []
			f.state.A2ZS = {"stock":1,"next":f.clock+40}
	pulse(f)


func pulse(f) -> void:
	var h: Dictionary = f.hero
	match f.code:
		"U006":
			var n: int = f.ranks[1]
			if n<1: return
			var ammo: Dictionary = f.state.A2ZS
			if ammo.stock<n and ammo.next<=f.clock+f.EPS:
				ammo.stock += 1
				ammo.next = f.clock+40
				f.refresh_commands()
			for u in [h]+controlled(f):
				var safe: bool = f.clock>=u.get("out_of_combat",0)
				for point in f.state.webs:
					if u.pos.distance_to(point)>900: continue
					f.buff(u,"蛛网",0.2,{"move":(0.15+0.05*n)*(2 if safe else 1),"regen":2*n,"pathing":int(safe)})
					if f.clock>=u.get("reveal",0): f.buff(u,"隐身",0.2)
					break
		"UC42":
			if not f.state.has("doom"): return
			var doom: Dictionary = f.state.doom
			var v: Dictionary = doom.v
			if not f.alive(v):
				f.state.erase("doom")
				return
			if not doom.staff or not f.alive(h) or h.pos.distance_to(v.pos)>900: doom.left -= 1
			if f.clock+f.EPS>=doom.next:
				f.hit(v,doom.power,"末日",2)
				doom.next += 1
			if doom.left<=0:
				v.buffs.erase("末日")
				f.state.erase("doom")
			else: f.buff(v,"末日",0.2)
		"U008":
			if not f.alive(h): return
			var n: int = f.ranks[2]
			for u in [h]+controlled(f):
				if n: f.buff(u,"野性驱使",0.2,{"attack":0.1+0.05*n,"ias":10+5*n})
				if u!=h and f.has(h,"变狼"): f.buff(u,"变狼",0.2)
				if u.name=="狼" and f.ranks[0]>=3 and f.clock>=u.get("reveal",0): f.buff(u,"隐身",0.2)
		"H00R":
			if f.has(h,"血肉傀儡") and f.alive(h):
				for u in f.around(h.pos,775):
					var d: float = h.pos.distance_to(u.pos)
					var amp: float = 0.15+0.05*f.ranks[3]+(0.1 if f.scepter else 0.0)
					if d>200: amp -= 0.15*(d-150)/625
					f.buff(u,"瘟疫",0.2,{"taken":amp,"move":-0.09})
			for z in controlled(f):
				if z.name!="僵尸": continue
				var n: int = f.ranks[2]
				if not f.alive(z.hunt) or not f.alive(z.tomb):
					z.hp = 0
				elif z.hunt.hp<100*n or z.hunt.hp/z.hunt.max_hp<0.15+0.05*n:
					f.buff(z,"嗜血",0.2,{"ias":50,"move":0.5})


func allow(f,o:Dictionary) -> bool:
	if o.id in ["A10R","A180"]: return fodder(f,o,1)
	if o.id=="A2ZS" and f.state.A2ZS.stock==0: return f.fail("织网正在补充")
	return true


static func raise_dead(f,tomb:Dictionary,n:int) -> void:
	if not f.alive(tomb): return
	for u in f.around(tomb.pos,425+200*n):
		if u.get("static",false): continue
		var pos: Vector2 = u.pos+Vector2.from_angle(f.random.randf()*TAU)*105
		var z := companion(f,"僵尸",pos,30,37,45,35,128,1.6,0,375)
		z.hunt = u
		z.tomb = tomb
		f.buff(z,"魔免",35)


static func infernal(f,p:Vector2,n:int) -> void:
	var power := 50+25*n
	var hp := 600+300*n
	if f.scepter:
		power = [56,75,94][n-1]
		hp = roundi(hp*0.75)
	var golem := companion(f,"地狱火",p,hp,power,power,60,225,1.2,3+3*n,300+20*n)
	golem.resist = 0.33
	f.every(60,1,func(g):
		if not g.alive(golem): return
		g.fx("ring",golem.pos,golem.pos,325,FIRE)
		for u in g.around(golem.pos,325): g.hit(u,20+10*n,"永久献祭",0,golem)
	)


static func eidolon(f,p:Vector2,n:int,can_split:bool) -> Dictionary:
	var attack_value := 9+10*n
	var u := companion(f,"虚灵体",p,160+20*n,attack_value-4,attack_value+4,35,450,1.5,1+n,250 if n<3 else 260)
	u.resist = 0.33
	u.sixth = 6 if can_split else 0
	return u


static func spider(f,p:Vector2,baby:bool) -> void:
	var u := companion(f,"小蜘蛛" if baby else "蜘蛛幼虫",p,175 if baby else 450,
		9 if baby else 18,10 if baby else 19,60,100,1.35,0,350)
	u.resist = 0.33


static func vortex(f,at:Vector2,n:int) -> void:
	var tick := [0]
	channel(f,4,80,0.05,func(g):
		tick[0] += 1
		if tick[0]%4==0: g.fx("ring",at,at,425,DARK,0.26)
		for u in g.around(at,425):
			if not u.get("static",false): u.pos = u.pos.move_toward(at,2)
			g.disable(u,0.08,"眩晕",true)
			if tick[0]%20==0:
				g.hit(u,n*(50 if u.pos.distance_to(at)<=200 else 25),"黑洞")
				if g.scepter and g.ranks[2]: g.hit(u,u.max_hp*(0.0225+0.0075*g.ranks[2]),"午夜凋零",2)
	)


func commands(f,s: Array) -> void:
	match f.code:
		"UC42":
			setup(s,"usuu",[
				"吞下小兵，每秒消化 20 生命。完成后获得额外金钱。",
				"脚下的焦土持续灼烧敌人，增加自身移速并回复生命。",
				"等级是对应倍数或 25 时，额外造成最大生命 20% 的伤害。",
				"目标无法施法并持续受到纯粹伤害。神杖使附近目标暂停倒计时。"])
		"E01C":
			setup(s,"ubgg",[
				"连接周围敌人，分摊其中一个目标受到伤害的 25%，持续 25 秒。",
				"连续 11 秒治疗友军或伤害敌人。",
				"持续施法至多 16 秒。敌人减速逐渐叠加到 84%。",
				"砸下地狱火，眩晕周围敌人。神杖额外召出一只。"])
		"H00R":
			setup(s,"gbgs",[
				"偷取范围内每个敌方英雄 4 点力量，持续 40 秒。",
				"从附近单位抽取生命，治疗友军或伤害敌人。",
				"墓碑每 3 秒在每名敌人身边召出僵尸。",
				"变身 30 秒。敌人越近，受到的伤害越高。染疫敌人死亡时回复生命。"])
		"Uktl":
			setup(s,"ubgg",[
				"每隔 2 秒造成一次伤害与眩晕，共 3 次。",
				"将小兵转化成三只虚灵体，每只攻击六次后可分裂一次。",
				"每秒按区域内敌人最大生命值造成伤害，持续 11 秒。",
				"持续施法 4 秒，向中心吸引并控制敌人。神杖叠加午夜凋零。"])
		"U008":
			setup(s,"ssss",[
				"召唤两只狼，持续 55 秒。升级后可暴击、隐身和回血。",
				"强化所有友方英雄与召唤物的攻击，持续 10 秒。",
				"自己与召唤物获得攻击和攻速加成。",
				"变身 18 秒，自己和召唤物固定以 650 速度移动。"])
		"U006":
			setup(s,"ugss",[
				"命中后两秒内目标死亡，在尸体旁孵化幼虫。",
				"首层可立即使用，每 40 秒补充一层。网中提升回复和移速。",
				"普攻使目标减速并有几率落空。",
				"提升攻击力和普攻吸血，持续 14 秒。"])
	if f.code=="U006" and f.ranks[1]:
		stock(f,s[1],f.ranks[1])
		s[1].cost = 50
		if not f.state.A2ZS.stock: s[1].cd = 40

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A10R":
			var time := ceilf(v.hp/20)
			v.hp = 0
			f.buff(h,name,time)
			f.after(time,func(g):
				if not g.alive(h): return
				g.state.gold = g.state.get("gold",0)+25*n
				g.note("吞噬 · 额外金钱 +%d" % (25*n),GOLD)
			)
		"A1OP":
			var time := 8+2*n
			var power := 6+6*n
			f.buff(h,name,time,{"move":0.16,"regen":power})
			f.every(time,1,func(g):
				if g.alive(h): g.area(h.pos,600,power,name,0,0,FIRE)
			)
		"A094":
			var bonus: bool = v.level%(7-n)==0 or v.level==25
			f.hit(v,75+50*n,name)
			if bonus: f.hit(v,v.max_hp*0.2,name)
			f.disable(v,0.03)
		"A0MU":
			f.state.doom = {"v":v,"left":160 if f.scepter else 150,"next":f.clock+1,"staff":f.scepter,
				"power":20+20*n if f.scepter else 5+15*n}
			f.buff(v,name,0.25)
			f.fx("bolt",h.pos,v.pos,35,FIRE)
		"A0J5":
			var pool: Array = f.around(v.pos,725)
			pool.erase(v)
			pool.push_front(v)
			var group := pool.slice(0,n+2)
			for u in group:
				f.buff(u,name,25)
				f.fx("strip",v.pos,u.pos,12,DARK,1.1)
			f.state.bonds.append({"units":group,"end":f.clock+25})
		"A0AS":
			f.buff(v,name,11)
			f.every(11,1,func(g):
				if v.team==0: g.heal(v,5+10*n)
				else: g.hit(v,5+10*n,name)
			)
		"A06P":
			var slow_amount := [0.0]
			channel(f,16,64,0.25,func(g):
				slow_amount[0] = minf(0.84,slow_amount[0]+0.0175*n)
				g.fx("zone",p,p,650,DARK,0.28)
				for u in g.around(p,650): slow(g,u,name,3,slow_amount[0])
			)
		"S008":
			f.fx("warn",p,p,600,FIRE,0.5)
			f.after(0.5,func(g):
				g.fx("ring",p,p,600,FIRE)
				for u in g.around(p,600): g.disable(u,1,"眩晕",true)
				infernal(g,p+Vector2(-80,0) if g.scepter else p,n)
				if g.scepter: g.after(0.3,func(b): infernal(b,p+Vector2(80,0),n))
			)
		"A15S":
			f.fx("ring",p,p,350,NATURE)
			for u in f.around(p,350):
				if f.has(u,"魔免"): continue
				if u.player:
					var loss := mini(4,maxi(0,int(u.base.str)-1))
					attribute(u,"str",-loss)
					attribute(h,"str",loss)
					f.buff(h,name,40)
					f.buff(u,name,40)
					f.after(40,func(_g):
						attribute(u,"str",loss)
						attribute(h,"str",-loss)
					)
				f.hit(u,n*40-20,name)
		"A0R5":
			var count := 0
			var power := 14+4*n
			for u in f.around(h.pos,1325,-1):
				if u==v or u==h or f.has(u,"魔免") and u.name!="僵尸": continue
				if u.name!="僵尸": u.hp = maxf(1,u.hp-power)
				f.fx("bolt",u.pos,v.pos,18,NATURE)
				if v.team==0: f.heal(v,power)
				else: f.hit(v,power,name)
				count += 1
				if count>=8+2*n: break
		"A15V":
			var tomb := ward(f,name,p,200*n,0,10+5*n)
			tomb.armor = 5
			f.every(ceili((10+5*n)/3.0),3,func(g): raise_dead(g,tomb,n),0)
		"A15J": f.buff(h,name,30)
		"A0I7":
			f.every(3,2,func(g):
				if not g.alive(v): return
				g.hit(v,10+15*n,name)
				g.disable(v,0.25*n)
			,0)
		"A180":
			v.hp = 0
			for i in 3: eidolon(f,p+Vector2.from_angle(i*TAU/3)*80,n,true)
		"A0B1":
			f.fx("zone",p,p,625,DARK,11)
			f.every(11,1,func(g):
				for u in g.around(p,625): g.hit(u,u.max_hp*(0.0225+0.0075*n),name,2)
			)
		"A1BX": vortex(f,p,n)
		"A03D":
			for u in controlled(f):
				if u.name=="狼": u.hp = 0
			for i in [-1,1]:
				var wolf := companion(f,"狼",h.pos+Vector2(80,i*95),160+40*n,[18,27,34,43][n-1],
					[21,30,40,49][n-1],55,128,1.30-0.05*n,1,380+20*n)
				wolf.resist = 0.80
				if n==4: f.buff(wolf,"回复",55,{"regen":15})
		"A0ZF":
			for u in f.around(h.pos,99999,0): f.buff(u,name,10,{"dmg":2+n*12 if u.player else 5*n})
		"A093":
			f.buff(h,"变身中",1.5)
			f.after(1.5,func(g): g.buff(h,name,18))
		"A0BH":
			projectile(f,h.pos,v,1200,NATURE,func(g,t):
				if not g.has(t,"魔免"):
					g.buff(t,name,2)
					g.hit(t,75*n,name)
			)
		"A2ZS":
			var ammo: Dictionary = f.state.A2ZS
			if ammo.stock==n: ammo.next = f.clock+40
			ammo.stock -= 1
			if ammo.stock==0: f.cooldowns.A2ZS = ammo.next
			f.state.webs.append(p)
			if f.state.webs.size()>2*n: f.state.webs.pop_front()
			f.fx("ring",p,p,900,NATURE,0.6)
		"A0WQ": f.buff(h,name,14,{"dmg":40+20*n})


func attack(f,source:Dictionary,v:Dictionary,value:float) -> float:
	if f.code=="U008":
		if source==f.hero and f.has(source,"变狼"): return crit(f,source,value,30,1.7)
		if source.name=="狼" and source.get("master",{})==f.hero and f.ranks[0]>=2:
			source.reveal = f.clock+1.7
			source.buffs.erase("隐身")
			return crit(f,source,value,30,1.7)
	if f.code=="U006" and (source==f.hero or source.get("master",{})==f.hero):
		source.reveal = f.clock+2
		source.buffs.erase("隐身")
		if source.name=="蜘蛛幼虫":
			f.buff(v,"寄生",2)
	return value


func landed(f,source:Dictionary,v:Dictionary,amount:float) -> void:
	if source==f.hero and f.code=="U006":
		var n: int = f.ranks[2]
		if n and not f.has(v,"魔免"): f.buff(v,"麻痹之咬",2,{"move":-0.1*n,"miss":0.2+0.1*n})
		if f.has(source,"极度饥渴"): f.heal(source,amount*(0.4+0.2*f.ranks[3]))
	if source.get("master",{})!=f.hero: return
	match source.name:
		"地狱火":
			if roll(f,40):
				for u in f.around(v.pos,300): f.hit(u,50+50*f.ranks[3],"烈焰之拳",1,source)
		"僵尸":
			var old: float = v.buffs["僵尸撕咬"].mods.move if f.has(v,"僵尸撕咬") else 0
			f.buff(v,"僵尸撕咬",2.5,{"move":old-0.07})
		"虚灵体":
			if source.sixth<=0: return
			source.sixth -= 1
			if source.sixth==0 and f.alive(source):
				eidolon(f,source.pos+Vector2(0,90),f.ranks[1],false)
				source.hp = source.max_hp
				source.until += 6
		"蜘蛛幼虫":
			if f.alive(v) and not f.has(v,"魔免"):
				var time := 2 if v.player else 6
				if not f.has(v,"麻痹毒素"): dot(f,v,time,1,8,"麻痹毒素")
				f.buff(v,"麻痹毒素",time,{"move":-0.15})


func hit(f,v:Dictionary,value:float,_source:Dictionary,_kind:int,label:String) -> void:
	if f.code=="U006" and (v==f.hero or v.get("master",{})==f.hero):
		v.out_of_combat = f.clock+3
	if f.code=="E01C" and label!="致命连接" and value>10 and value<6000:
		for group in f.state.bonds.duplicate():
			if group.end<=f.clock:
				f.state.bonds.erase(group)
				continue
			if v not in group.units: continue
			for u in group.units:
				if u==v or not f.alive(u): continue
				f.fx("bolt",v.pos,u.pos,12,DARK,0.18)
				f.hit(u,value*0.25,"致命连接",2)


func death(f,v:Dictionary,_source:Dictionary) -> void:
	if f.code=="H00R" and f.has(v,"瘟疫"):
		var pct := (0.1 if f.scepter else 0.06) if v.player else (0.03 if f.scepter else 0.02)
		f.heal(f.hero,pct*f.hero.max_hp)
	if f.code=="U006" and v.team==1:
		if f.has(v,"孵化蜘蛛"):
			for i in f.ranks[0]: spider(f,v.pos+Vector2.from_angle(i*TAU/f.ranks[0])*86,false)
		if f.has(v,"寄生"): spider(f,v.pos,true)
