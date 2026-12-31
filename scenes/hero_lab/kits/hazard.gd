extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	var n: int = f.ranks[2]
	match f.code:
		"N00R":
			f.state.anchor = f.summon("近战兵",0,Vector2(610,145),550,21,99999)
		"UC76":
			if n: f.buff(f.hero,"巫术精研",99999,{"move":0.05*n})
		"UC60":
			f.state.absorbed = 0.0
			f.state.charges = 0
			f.state.spend = 0
			f.state.layers = 4
			cloak(f)
	pulse(f)


func allow(f,o:Dictionary) -> bool:
	if o.id=="A0R0" and o.victim==f.hero:
		o.victim = f.state.anchor
		o.point = f.state.anchor.pos
	if o.id=="A2VO" and f.hero.ready>f.clock: return f.fail("尚未到攻击间隔")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	match f.code:
		"E02J":
			for v in f.around(h.pos,99999):
				if not v.has("past"): v.past = []
				v.past.append(v.pos)
				if v.past.size()>41: v.past.pop_front()
		"N00R":
			var n: int = f.ranks[2]
			if n: aura(f,"衰退光环",900,{"attack":-0.10-0.08*n},1)
		"Ekee":
			if f.has(h,"脉冲新星") and f.clock+0.00001>=f.state.pulse_at:
				if h.mp<20*f.ranks[3]:
					h.buffs.erase("脉冲新星")
					f.refresh_commands()
				else:
					drain(h,20*f.ranks[3])
					nova(f)
		"N0HP":
			if f.state.has("tracer"):
				if f.clock-f.state.tracer.at>30: release_ice(f)
			for u in f.around(h.pos,99999):
				if f.has(u,"寒霜之足") and u.pos.distance_to(u.start_pos)>765: u.buffs.erase("寒霜之足")
				if f.has(u,"冰晶爆轰"): shatter(f,u)


static func nova(f) -> void:
	f.state.pulse_at = f.clock+1
	f.area(f.hero.pos,450,70+30*f.ranks[3]+60*int(f.scepter),"脉冲新星",0,0,DARK)


static func cloak(f) -> void:
	var n: int = f.ranks[2]
	if not n: return
	var layers: int = f.state.layers
	f.buff(f.hero,"守墓人的斗篷",99999,{"armor":layers*[1,2,4,5][n-1],
		"resist":(1-f.hero.resist)*layers*[0.03,0.06,0.12,0.16][n-1]})


static func soul_count(f) -> void:
	var count := mini(f.ranks[1]+2,floori(f.state.absorbed/110.0))
	if count!=f.state.charges:
		f.state.charges = count
		f.refresh_commands()


static func shatter(f,u:Dictionary) -> void:
	if u.hp>0 and u.hp<u.max_hp*(0.09+0.01*f.ranks[3]):
		u.buffs.erase("冰晶爆轰")
		f.hit(u,u.hp,"冰晶碎裂",3)


static func frost(f,v:Dictionary,n:int) -> void:
	if not f.alive(v) or f.has(v,"冰晶爆轰"): return
	var time := 17 if f.scepter else 7+n
	f.buff(v,"冰晶爆轰",time)
	dot(f,v,time,1,[12.5,20,32][n-1],"冻伤")


static func release_ice(f) -> void:
	var t: Dictionary = f.state.tracer
	f.state.erase("tracer")
	f.refresh_commands()
	var n: int = f.ranks[3]
	var seconds: float = f.clock-t.at
	var end: Vector2 = t.origin+t.dir*1500*seconds
	var from: Vector2 = f.hero.pos
	var rad := minf(1000,275+50*seconds)
	var length := from.distance_to(end)
	var travel := minf(2,length/1500)
	f.fx("shot",from,end,45,ICE,travel)
	f.fx("warn",end,end,rad,ICE,travel)
	for u in f.around(from,length+300):
		var close := Geometry2D.get_closest_point_to_segment(u.pos,from,end)
		if u.pos.distance_to(close)<275:
			f.after(travel*from.distance_to(close)/maxf(length,1),func(g): frost(g,u,n))
	f.after(travel,func(g):
		for u in g.around(end,rad):
			frost(g,u,n)
			g.hit(u,150+100*n,"冰晶爆轰")
		g.fx("ring",end,end,rad,ICE)
	)


static func illusion(f,v:Dictionary,time:float,n:int) -> void:
	var factor := 0.8+0.2*n if f.scepter else 0.6+0.1*n
	var a: Dictionary = f.summon(v.name,0,v.pos+Vector2(0,80),v.max_hp,1,time)
	a.code = v.code
	a.kind = "幻象"
	a.auto = true
	a.base = v.base.duplicate()
	a.armor = v.armor
	f.buff(a,"复制体",time,{"attack":factor-1,"taken":2.0})


static func liquid(f,at:Vector2,n:int) -> void:
	f.fx("ring",at,at,300,FIRE)
	for t in f.around(at,300):
		slow(f,t,"液态火",5,0,10+10*n)
		dot(f,t,10,0.5,4+2*n,"液态火")


static func sting(f,v:Dictionary,full:bool) -> void:
	var n: int = f.ranks[1]
	if not n or not f.alive(v) or f.has(v,"魔免"): return
	if not full and f.has(v,"毒刺") and v.get("full",false): return
	v.full = full
	v.poison_at = f.clock
	var token: float = f.clock
	var time := 3+3*n
	slow(f,v,"毒刺",time,0.09+0.01*n)
	f.every(time,1,func(g):
		if v.poison_at==token: g.hit(v,5*n*(1.0 if full else 0.5),"毒刺")
	)



func commands(f,s: Array) -> void:
	match f.code:
		"E00P":
			setup(s,"ggug",[
				"冰息减速，随后火焰灼烧 5 秒。",
				"0.5 秒后冰封路径，触碰者受到 50 伤害，冻结到路径结束。",
				"普攻时溅射燃烧，降低附近敌军攻速 5 秒。",
				"在身前铺火 7 秒，神杖强化距离、伤害和持续时间。"])
		"E02J":
			setup(s,"uugg",[
				"对同一目标及附近敌人连续落下四次闪电。",
				"把目标送回 4 秒前的位置。可打开反击后等靶子走近再试。",
				"1.2 秒后生成圆形屏障，敌人不能步行穿越。",
				"在 425 范围内沉默敌人，风暴每 0.25 秒增伤，神杖延长到 7 秒。"])
		"N00R":
			setup(s,"ggsa",[
				"指定区域落下六波火雨，附加两秒灼烧。",
				"深渊存在 7 秒，首次踏入的敌人受到 100 伤害并被缠绕。",
				"削弱附近敌人攻击，敌人死亡时暂时夺取攻击力。",
				"延迟后将自身及身边友军传至友方单位，可提前取消。默认传送到远处近战兵。"])
		"Ekee":
			setup(s,"gsus",[
				"短暂延迟后裂开地面，范围伤害并击晕 2 秒。",
				"十秒内随机引爆四十次，伤害分散到附近敌人。",
				"雷电在敌人间弹射，每次减速 75%。",
				"开关技能，每秒消耗魔法并对附近单位造成伤害。神杖每跳增加 60 伤害。"])
		"UC76":
			setup(s,"ggss",[
				"发出锥形蝠群，攻击行进方向的敌人。",
				"令指定区域内的敌人无法施法。",
				"加速，减少蝠群和沉默的魔耗及冷却，增加恶灵数量。",
				"恶灵持续攻击敌人 30 秒，归来时回复造成伤害的 25%。"])
		"EC57":
			setup(s,"gsgs",[
				"击中直线上的敌人并减速，之后每三秒毒发一次。",
				"使攻击目标中毒并减速。守卫附加一半毒伤。",
				"召唤魔免的瘟疫守卫自动攻击附近敌人，持续 40 秒。",
				"向周围散播不能致死的毒雾，神杖强化伤害与持续时间。"])
		"N0HP":
			setup(s,"uggg",[
				"四次冷伤后冻结。目标离开初始位置足够远会解除。",
				"放置持续 16 秒的冰霜漩涡，减速并降低魔抗。",
				"提高范围内友军接下来几次普攻的魔法伤害，始终作用于自己。",
				"先放出探路冰球，在所需位置按释放键爆破。禁止回血，低血量时碎裂。"])
		"UC60":
			setup(s,"uuss",[
				"偷取敌人 32% 移速及 64 攻速，持续 3 至 6 秒。",
				"附近英雄每受 110 伤害获得一格，累计 6 秒后失效，每格增加 65 伤害。",
				"四层护甲与魔抗，每次受击消耗一层，6 秒后恢复。",
				"召唤两只佣兽，神杖三只。连续攻击逐渐变弱，石像形态可以恢复。"])
		"H00N":
			setup(s,"gbag",[
				"将范围内敌人拉到中心并造成魔法伤害。",
				"让友军或敌人对周围敌人持续放电，携带者不受影响。",
				"使友军短时间达到最高移动速度。",
				"敌方英雄穿越墙壁将受伤并产生为我方作战的复制体，神杖强化输出。"])
	match f.code:
		"E00P":
			if f.scepter: s[3].reach = 1600
		"N00R":
			if f.state.has("gate"):
				s[3].id = "A2MB"
				s[3].target = "self"
				s[3].label = "取消传送"
				s[3].reach = 0
				s[3].cost = 0
				s[3].point = 0
				s[3].cd = 0
		"Ekee":
			s[3].point = 0
			if f.has(f.hero,"脉冲新星"):
				s[3].cost = 0
				s[3].label = "关闭新星"
		"UC76":
			var n: int = f.ranks[2]
			if n:
				for i in 2:
					s[i].cost -= 5+5*n
					s[i].cd -= n
		"EC57":
			if f.scepter and f.ranks[3]==3: s[3].cd = 60
		"N0HP":
			if f.state.has("tracer"):
				s[3].id = "A1MN"
				s[3].target = "self"
				s[3].label = "释放冰晶"
				s[3].reach = 0
				s[3].cost = 0
				s[3].point = 0
				s[3].cd = 0
		"UC60":
			s[1].label += " ×%d" % f.state.charges
			if f.state.has("flock"):
				f.extra("A2J1","石像形态","F",s[3].rank,0,26)
				s[-1].target = "self"
				s[-1].tip = "让佣兽落地击晕附近敌人。石像状态持续八秒，恢复生命与攻击力。"

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A0O7":
			walk_line(f,o.origin,o.dir,750,210,1050,ICE,func(g,u,_a):
				slow(g,u,name,5,0.3,20)
			)
			f.after(0.3,func(g):
				walk_line(g,o.origin,o.dir,750,210,1050,FIRE,func(b,u,_a):
					dot(b,u,10,0.5,10*n-2,name)
				)
			)
		"A0O6":
			var end: Vector2 = o.origin+o.dir*1100
			var time := 0.6+0.4*n
			var seen := []
			f.fx("wave",o.origin,end,150,ICE,0.5)
			f.after(0.5,func(g): g.fx("strip",o.origin,end,150,ICE,time))
			for i in roundi(time*20):
				f.after(0.5+0.05*i,func(g):
					for u in g.around(o.origin,1250):
						if u in seen or g.has(u,"魔免"): continue
						if u.pos.distance_to(Geometry2D.get_closest_point_to_segment(u.pos,o.origin,end))<=150:
							seen.append(u)
							g.hit(u,50,name)
							g.disable(u,time-i*0.05,"冻结")
				)
		"A2VO":
			orb(f,v)
			f.after(h.pos.distance_to(v.pos)/1000,func(g): liquid(g,v.pos,n))
		"A0O5":
			var time := 14 if f.scepter else 7
			var length := 1600 if f.scepter else 900
			var power := 75+50*n if f.scepter else 60+40*n
			var end: Vector2 = o.origin+o.dir*length
			f.fx("strip",o.origin,end,225,FIRE,time)
			for i in range(1,time*4+1):
				f.after(0.25*i,func(g):
					var front: Vector2 = o.origin+o.dir*minf(length,i*(750 if g.scepter else 375))
					for u in g.around(o.origin,length+225):
						if u.pos.distance_to(Geometry2D.get_closest_point_to_segment(u.pos,o.origin,front))<=225:
							g.hit(u,power*0.25,name)
				)
		"A1TV":
			f.buff(v,name,6)
			f.every(4,2,func(g):
				g.fx("bolt",v.pos-Vector2(0,250),v.pos,30,ICE)
				g.area(v.pos,240,20+20*n,name,0,0,ICE)
			,0)
		"A1SW":
			if f.has(v,"魔免"): return
			var old: Vector2 = v.past[0] if v.has("past") else p
			var t := minf(1.8,old.distance_to(p)/600)
			f.fx("shot",p,old,40,DARK,t)
			f.after(t,func(g):
				if g.alive(v) and not g.has(v,"魔免"):
					v.pos = old
					g.fx("ring",old,old,150,DARK)
			)
		"A1SU":
			f.fx("warn",p,p,325,ICE,1.2)
			f.after(1.2,func(g):
				var time := 2.0+0.5*n
				g.state.fence = {"at":p,"radius":325,"until":g.clock+time}
				g.fx("zone",p,p,325,ICE,time)
			)
		"A1U6":
			var count := 28 if f.scepter else 20
			f.fx("zone",p,p,425,DARK,count*0.25)
			for i in count:
				f.after((i+1)*0.25,func(g):
					for u in g.around(p,425):
						g.disable(u,0.5,"沉默")
						if g.scepter: g.disable(u,0.5,"禁物")
						g.hit(u,0.25*(150+50*n)*(i+1)/count,name)
				)
		"A01I":
			f.every(6,1,func(g):
				g.area(p,400,10+15*n,name,0,0,FIRE)
				for u in g.around(p,400): g.buff(u,"灼烧",2.01)
			,0.5)
			f.every(7,1,func(g):
				for u in g.units:
					if g.has(u,"灼烧"): g.hit(u,5*n,"灼烧")
			,1.5)
		"A0RA":
			var seen := []
			f.fx("zone",p,p,275,DARK,7)
			f.every(70,0.1,func(g):
				for u in g.around(p,275):
					if u in seen: continue
					seen.append(u)
					g.hit(u,100,name)
					g.disable(u,0.5+0.5*n,"缠绕",true)
			,0)
		"A0R0":
			var time := 6-n
			f.state.gate = v
			f.fx("warn",v.pos,v.pos,210,DARK,time)
			f.buff(h,"黑暗之门",time)
			f.after(time,func(g):
				if not g.state.has("gate"): return
				g.state.erase("gate")
				g.refresh_commands()
				if g.alive(h) and g.alive(v):
					var delta: Vector2 = v.pos-h.pos
					for u in heroes(g,h.pos,450,0):
						if u!=v: u.pos += delta
			)
		"A2MB":
			h.buffs.erase("黑暗之门")
			f.state.erase("gate")
			f.note("已取消黑暗之门")
		"A06W": timed_area(f,p,0.35,125+25*n,name,60+60*n,2,GOLD)
		"A20T":
			f.every(40,0.25,func(g):
				var u := random_unit(g,g.around(h.pos,500))
				if not u.is_empty(): g.blast(u,9*n,name,1,0,0,FIRE)
			)
		"A06V":
			var current := v
			var seen := []
			for i in 3+n:
				var t: Dictionary = current
				seen.append(t)
				f.after(0.25*i,func(g):
					g.blast(t,20+60*n,name,0,0,0,ICE)
					slow(g,t,name,0.75,0.75)
				)
				current = f.nearest(t.pos,1,650,seen)
				if current.is_empty(): break
		"A21F":
			if on_off(f,"脉冲新星"): nova(f)
		"A02M": f.line(o,700,110,[100,175,250,300][n-1],1100,name,0,0,DARK,300)
		"A0P6":
			f.fx("ring",p,p,425,DARK)
			for u in f.around(p,425): f.disable(u,2+n,"沉默")
		"A073":
			var count: int = [4,12,21][n-1]+(2+f.ranks[2] if f.ranks[2] else 0)
			var restored := [0.0]
			f.buff(h,name,30)
			for i in count:
				f.every(11,2.7,func(g):
					if not g.alive(h): return
					var t := random_unit(g,g.around(h.pos,700))
					if t.is_empty(): return
					projectile(g,h.pos,t,500,NATURE,func(b,u):
						restored[0] += b.hit(u,b.random.randi_range(53,58),name,1)*0.25
						b.fx("shot",u.pos,h.pos,22,NATURE,0.45)
					)
				,0.2+i*0.09)
			f.after(30.25,func(g): g.heal(h,restored[0]))
		"A173":
			walk_line(f,h.pos,o.dir,800,125,1200,NATURE,func(g,u,_pt):
				if g.has(u,"魔免"): return
				g.hit(u,25*n,name)
				dot(g,u,5,3,30*n-30,name)
				for i in 15:
					g.after(i,func(b): slow(b,u,name,1,0.5*(1-i/15.0)))
			)
		"A0MS":
			var w := ward(f,name,p,125*n-50,[11,21,32,42][n-1],40,600)
			w.poison = true
		"A013":
			var i: int = n-1+int(f.scepter)
			var time: int = [12,14,15,16][i]
			var power: int = [36,58,81,108][i]
			f.fx("ring",h.pos,h.pos,830,NATURE,0.7)
			for u in f.around(h.pos,830):
				f.buff(u,name,time)
				f.every(time,1,func(g):
					if not g.alive(u) or u.hp<=1: return
					g.hit(u,minf(power,maxf(0,u.hp/(1.0-u.resist)-2)),name)
				)
		"A1MG":
			v.start_pos = v.pos
			f.buff(v,name,4.1)
			for time in [0.8,1.6,2.5,3.4]:
				f.after(time,func(g):
					if g.has(v,name): g.hit(v,25+12.5*n,name)
				)
			f.after(4,func(g):
				if g.has(v,name): g.disable(v,0.5+0.75*n,"冻结")
			)
		"A1HS":
			f.fx("zone",p,p,250,ICE,16)
			f.every(80,0.2,func(g):
				for t in g.around(p,250):
					var k := 0.1+0.05*n
					g.buff(t,name,0.3,{"move":-k,"resist":-k})
			,0)
		"A1HQ":
			var friends := heroes(f,p,525,0)
			if h not in friends: friends.append(h)
			for u in friends:
				f.buff(u,name,30,{"ias":-20})
				u.ice_hits = 2+n
		"A1MI": f.state.tracer = {"at":f.clock,"origin":o.origin,"dir":o.dir}
		"A1MN": release_ice(f)
		"A08X":
			slow(f,v,name,2+n,0.32,64)
			f.buff(h,name,2+n,{"move":0.32,"ias":64})
		"A1NA":
			var amount: int = 20+65*f.state.charges
			f.state.spend += 1
			f.state.absorbed = 0.0
			soul_count(f)
			f.blast(v,amount,name,0,0,1000,DARK)
		"A1NE":
			for old in f.state.get("flock",[]): old.hp = 0
			f.state.flock = []
			for i in 2+int(f.scepter):
				var u: Dictionary = f.summon("佣兽",0,h.pos+Vector2(-60,(i-0.5)*110),150+150*n,10,99999,160,0.4)
				u.auto = true
				u.strength = 7
				u.armor = n-1
				f.buff(u,"魔免",99999)
				f.state.flock.append(u)
		"A2J1":
			for u in f.state.flock:
				if not f.alive(u): continue
				f.disable(u,8,"冻结",true)
				f.buff(u,"无敌",8)
				timed_area(f,u.pos,0.7,325,name,20+40*n,0.75+0.25*n,GOLD)
				f.every(8,1,func(g):
					g.heal(u,u.max_hp*0.15)
					u.strength = 7
				)
		"A0QE":
			var radius := 150+100*n
			f.fx("ring",p,p,radius,DARK)
			for u in f.around(p,radius):
				if f.has(u,"魔免"): continue
				shift(f,u,p,0.5)
				f.disable(u,0.5)
				f.after(0.5,func(g): g.hit(u,40*n,name))
		"A0QG":
			var token: float = f.clock
			v.shell_start = token
			f.buff(v,name,20)
			f.every(200,0.1,func(g):
				if not g.alive(v) or v.shell_start!=token: return
				g.fx("ring",v.pos,v.pos,250,DARK,0.3)
				for enemy in g.around(v.pos,250):
					if enemy!=v: g.hit(enemy,1+2*n,name)
			)
		"A0R7": f.buff(v,name,1.5+1.5*n,{"speed":522})
		"A0QK":
			var axis: Vector2 = o.dir.orthogonal()*500
			var images := {}
			f.fx("strip",p-axis,p+axis,32,DARK,15*n)
			for step in 150*n:
				f.after(step*0.1,func(g):
					for t in heroes(g,p,600):
						if t.pos.distance_to(Geometry2D.get_closest_point_to_segment(t.pos,p-axis,p+axis))>48: continue
						if g.has(t,"魔免") or g.alive(images.get(t.code,{})): continue
						g.hit(t,150,name)
						illusion(g,t,15*n-step*0.1,n)
						images[t.code] = g.units[-1]
				)


func attack(f,source:Dictionary,_v:Dictionary,value:float) -> float:
	if source.has("strength"):
		var bonus: int = source.strength*[8,14,22][f.ranks[3]-1]
		if source.strength>0:
			source.strength -= 1
			f.after(15,func(_g): source.strength = mini(7,source.strength+1))
		return value+bonus
	return value


func landed(f,source:Dictionary,v:Dictionary,_amount:float) -> void:
	if f.code=="EC57" and (source==f.hero or source.has("poison")): sting(f,v,source==f.hero)
	if f.has(source,"极寒之触") and v.player:
		source.ice_hits -= 1
		f.hit(v,40+10*f.ranks[2],"极寒之触")
		if source.ice_hits<=0: source.buffs.erase("极寒之触")


func hit(f,v:Dictionary,value:float,source:Dictionary,_kind:int,label:String) -> void:
	if f.code=="N0HP" and f.has(v,"冰晶爆轰"): shatter(f,v)
	if f.code!="UC60" or v==source or value<=2: return
	if v==f.hero and f.state.layers>0:
		f.state.layers -= 1
		cloak(f)
		f.after(6,func(g):
			g.state.layers += 1
			cloak(g)
		)
	if v.player and f.ranks[1] and v.pos.distance_to(f.hero.pos)<1400 and not label.begins_with("灵魂超度"):
		f.state.absorbed += value
		var token: int = f.state.spend
		soul_count(f)
		f.after(6,func(g):
			if token==g.state.spend:
				g.state.absorbed = maxf(0,g.state.absorbed-value)
				soul_count(g)
		)


func death(f,v:Dictionary,_source:Dictionary) -> void:
	if f.code=="N00R" and f.ranks[2] and v.team==1 and v.pos.distance_to(f.hero.pos)<=900:
		var tag := "衰退增伤 "+str(f.state.get("earned",0))
		f.state.earned = f.state.get("earned",0)+1
		f.buff(f.hero,tag,25+5*f.ranks[2],{"dmg":30 if v.player else 5})
