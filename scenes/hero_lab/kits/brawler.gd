extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	var n: int = f.ranks[2]
	if f.code=="Hlgr" and n: f.buff(f.hero,"龙族血统",99999,{"armor":3*n,"regen":1+n})
	pulse(f)


func allow(f,o: Dictionary) -> bool:
	if o.id in ["A0B4","A2CI"] and not o.victim.player: return f.fail("只能指向英雄")
	if o.id=="A0QN" and f.hero.ready>f.clock: return f.fail("尚未到攻击间隔")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h): return
	var n: int = f.ranks[2]
	match f.code:
		"H00Q":
			if n:
				var stacks := clampi(floori((100-floorf(h.hp*100/h.max_hp))/7.0),1,14)
				f.buff(h,"狂战士之血",0.25,{"ias":stacks*(12+2*n),"resist":(1-h.resist)*stacks*(3+n)*0.01})
		"Udre":
			if n and (f.night or f.has(h,"夜幕降临")):
				f.buff(h,"黑夜猎手",0.2,{"move":0.15+0.05*n,"ias":30+15*n})
		"Naka":
			for v in heroes(f,h.pos,99999):
				if not f.has(v,"追踪术"): continue
				for u in f.around(v.pos,900,0): f.buff(u,"追踪加速",0.3,{"move":0.2})
		"O00J":
			var lv: int = f.ranks[1]
			if lv:
				var amp := 1.5 if f.has(h,"神行太保") else (0.5 if f.remaining("A30F")>0 else 1.0)
				aura(f,"神行光环",900,{"move":(0.02+0.04*lv)*amp})
		"E02K":
			var foe: Dictionary = f.state.get("duel",{})
			if f.has(h,"决斗") and f.alive(foe) and h.ready<=f.clock and not f.disabled(h):
				h.dir = h.pos.direction_to(foe.pos)
				if h.pos.distance_to(foe.pos)>h.base.reach:
					f.walk_step(h,foe.pos,0.1*f.speed(h))
				else:
					h.ready = f.clock+f.attack_period(h)
					f.strike(h,foe)
		"H00T":
			for cog in f.state.get("cogs",[]):
				if not f.alive(cog) or not cog.charged: continue
				for v in f.around(cog.pos,180):
					if v.pos.distance_to(cog.center)<200 or v.max_mp<1 or f.has(v,"魔免"): continue
					cog.charged = false
					var power: int = 40*(1+f.ranks[1])
					drain(v,power)
					f.hit(v,power,"齿轮放电")
					f.disable(v,0.84)
					shift(f,v,v.pos+cog.center.direction_to(v.pos)*300,0.84)
					break


static func quills(f) -> void:
	var n: int = f.ranks[1]
	if not n: return
	f.fx("ring",f.hero.pos,f.hero.pos,625,GOLD)
	for u in f.around(f.hero.pos,625):
		var value: int = 20*n+(28+2*n)*u.get("needles",0)
		f.hit(u,mini(400,value),"刺针扫射",1)
		u.needles = u.get("needles",0)+1
		f.after(14,func(_g): u.needles -= 1)


static func warpath(f) -> void:
	var n: int = f.ranks[3]
	if not n: return
	f.state.rage = f.state.get("rage",0)+1
	update_rage(f,n)
	f.after(14,func(g):
		g.state.rage -= 1
		update_rage(g,n)
	)


static func update_rage(f,n:int) -> void:
	var k := mini(f.state.rage,4+n)
	if k==0: f.hero.buffs.erase("战意")
	else: f.buff(f.hero,"战意",14,{"dmg":k*(15+5*n),"move":k*(0.02+0.01*n)})


static func bash(f,v:Dictionary) -> void:
	var n: int = f.ranks[2]
	if not n: return
	f.hit(v,f.speed(f.hero)*(0.16+0.06*n),"巨力重击")
	f.disable(v,0.8+0.2*n,"眩晕",true)
	f.buff(f.hero,"重击加速",3,{"move":0.15})
	shift(f,v,v.pos+f.hero.pos.direction_to(v.pos)*(100+40*n),0.3)
	f.cooldowns.bash = f.clock+1.5


static func rush(f,v:Dictionary,n:int) -> void:
	var seen := []
	var token: int = f.state.get("channel_number",0)+1
	f.state.channel_number = token
	f.state.channel_until = f.clock+60
	f.cooldowns.A1P8 = f.clock+60
	charge_step(f,{"target":v,"seen":seen,"token":token,"rank":n})


static func charge_step(f,path:Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = path.target
	if not f.alive(v):
		v = f.nearest(v.pos)
		path.target = v
	if not f.alive(h) or not f.alive(v) or f.disabled(h) or f.state.channel_number!=path.token:
		f.cooldowns.A1P8 = f.clock+12
		if f.state.channel_number==path.token: f.state.channel_until = 0
		return
	h.dir = h.pos.direction_to(v.pos)
	h.pos = h.pos.move_toward(v.pos,(550+50*path.rank)/30.0)
	for u in f.around(h.pos,250):
		if u!=v and u not in path.seen:
			path.seen.append(u)
			bash(f,u)
	if h.pos.distance_to(v.pos)<100:
		f.cooldowns.A1P8 = f.clock+12
		f.state.channel_until = 0
		bash(f,v)
		f.disable(v,0.8+0.4*path.rank,"眩晕",true)
		return
	f.after(1.0/30.0,func(g): charge_step(g,path))


static func leap(f,v:Dictionary,n:int,at:Vector2) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h) or not f.alive(v) or f.disabled(h) or at.distance_to(v.pos)>1400:
		h.buffs.erase("魔免")
		return
	h.pos = h.pos.move_toward(v.pos,15)
	if h.pos.distance_to(v.pos)>=125:
		f.after(1.0/60.0,func(g): leap(g,v,n,at))
		return
	h.buffs.erase("魔免")
	f.hit(h,h.hp*0.35,"牺牲反噬")
	f.hit(v,v.hp*(0.65 if f.scepter else 0.35),"牺牲")
	slow(f,v,"牺牲",3+n,0.3+0.1*n)


static func finish_duel(f,winner:Dictionary) -> void:
	for u in [f.hero,f.state.duel]:
		for tag in ["决斗","沉默","嘲讽"]: u.buffs.erase(tag)
	f.state.erase("duel")
	if f.alive(winner):
		var power: int = 6+4*f.ranks[3]
		f.buff(winner,"决斗胜利",99999,{"dmg":winner.get("duel_bonus",0)+power})
		winner.duel_bonus = winner.get("duel_bonus",0)+power
		f.note("%s 赢得决斗 · 攻击 +%d" % [winner.name,power],GOLD)



func commands(f,s: Array) -> void:
	match f.code:
		"N016":
			setup(s,"sgss",[
				"近战形态增加生命、攻防和移速，10% 几率重击。再按切回远程。",
				"远程扔出五把斧，造成 75 伤害并减速。近战旋斧伤害并致盲。冷却独立。",
				"持续攻击同一目标逐次加快攻速，最多四层。",
				"全体友军增加 60 至 180 攻速，持续 7 秒。"])
		"Naka":
			setup(s,"ussu",[
				"投出飞镖，短暂眩晕并弹向 900 以内被追踪的其他英雄。",
				"攻击附带暴击和 3 秒减速。两次触发间隔 12 至 6 秒。",
				"短暂延迟后隐身，破隐攻击附加 30 至 120 伤害。",
				"追踪英雄 30 秒，附近友军加速。击杀时显示额外金币。"])
		"Hlgr":
			setup(s,"guss",[
				"喷出火焰，对前方敌人造成 90 至 300 伤害。",
				"近身击晕目标 2.5 至 3.25 秒。龙形态施法距离 400。",
				"增加每秒生命恢复和 3 至 12 点护甲。",
				"变龙 60 秒，增加 25 移速，攻击距离 500。绿龙腐蚀，红龙溅射，蓝龙减速。"])
		"H00Q":
			setup(s,"ausu",[
				"恢复友军生命 16 秒。生命低至 40% 时主属性的治疗贡献增至四倍。",
				"命中时消耗 15 生命，附加 8 秒可叠加的灼烧。",
				"每失去 7% 生命增加攻速和魔抗，至少一层，最多十四层。",
				"跃向目标，按双方当前生命造成 35% 魔法伤害。神杖将对敌比例提高到 65%。"])
		"H008":
			setup(s,"usss",[
				"减甲减速 5 秒，最多四层。",
				"625 范围物理伤害，14 秒内重复刺中不断增伤，单次上限 400。",
				"背后减伤最多 40%，侧面减半。背部累计承受超过 250 伤害自动喷针。",
				"每次施法提高攻击和移速，每层独立持续 14 秒。"])
		"E02K":
			setup(s,"gasu",[
				"按 330 区域内英雄和小兵数量增伤和加速。",
				"驱散友军负面状态，提高攻速及生命恢复，持续 5 秒。",
				"受攻击有几率反击一次并吸血，间隔至少 0.9 秒。",
				"双方强制互攻，获胜者在本次训练中永久增加 10、14 或 18 攻击。"])
		"Udre":
			setup(s,"uuss",[
				"伤害、打断并减速 2 秒，夜晚延长到 4 秒。",
				"沉默并让普攻有概率落空，夜晚更强。",
				"夜晚提升移速和攻速，配合上方夜晚开关试用。",
				"制造 50 秒夜晚，激活其余技能的夜间效果。"])
		"NC00":
			setup(s,"usss",[
				"眩晕 2 秒，结束后减速并灼烧 2 秒。",
				"附近友军普攻吸取伤害的 15% 至 30% 作为生命。",
				"攻击有几率造成 1.5 至 3 倍伤害。",
				"死亡时需要 160 魔法，3 秒后满状态复活，周围敌人减速 5 秒。"])
		"O00J":
			setup(s,"ussu",[
				"全场冲向目标，沿途触发巨力重击。可按 S 打断。",
				"提升附近友军速度。主动时增强光环，随后在冷却期间效果减半。",
				"17% 几率重击并击退，伤害随移动速度提高。",
				"出现在目标身后，造成伤害并触发重击。神杖增加范围和射程。"])
		"H00T":
			setup(s,"ssgg",[
				"每 0.7 秒随机轰击身边敌人，短暂眩晕，持续 10.5 秒。",
				"放下八枚齿轮围住身边单位，从外靠近会触电、失去魔法并被击退。",
				"朝任意地点发射火箭，爆炸半径 575，标记区域 10 秒。",
				"钩住路径上第一个单位，途中撞到的敌人受伤并眩晕。神杖冷却 12 秒。"])
	if f.code=="N016":
		s[0].point = 0
		var melee: bool = f.has(f.hero,"近战形态")
		s[1].id = "A21N" if melee else "A21M"
		s[1].label += "·近" if melee else "·远"
		s[1].cd = 12 if melee else 21-maxi(1,s[1].rank)
		s[1].reach = 0 if melee else 900
		s[1].target = "self" if melee else "ground"
		if not melee: s[1].point = 0.2
	if f.code=="Hlgr" and f.has(f.hero,"真龙形态"): s[1].reach = 400
	if f.code=="H00Q":
		s[1].point = f.hero.base.hit*f.attack_period(f.hero)/f.hero.base.bat
		if f.scepter: s[3].cd = 4
	if f.code=="O00J":
		s[0].cd = 12
		s[3].point = 0.73
		if f.scepter:
			s[3].reach = 850
			s[3].cd = 20
	if f.code=="H00T" and f.scepter: s[3].cd = 12

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A0BE":
			var active := on_off(f,"近战形态",{"armor":3,"dmg":15,"speed":30 if n==4 else 20})
			h.base.reach = 128 if active else 500
			h.base.bat = 1.55 if active else 1.7
			h.max_hp += 100 if active else -100
			h.hp = clampf(h.hp+(100 if active else -100),1,h.max_hp)
		"A21M":
			var seen := []
			for i in range(-2,3):
				walk_line(f,o.origin,o.dir.rotated(deg_to_rad(6.25*i)),900,90,1500,ICE,func(g,u,_q):
					if u in seen: return
					seen.append(u)
					g.hit(u,75,name)
					slow(g,u,name,2.25+0.75*n,0.3)
				)
		"A21N":
			var seen := []
			var step := [0]
			f.every(100,0.03,func(g):
				step[0] += 1
				var rad := 80+7*mini(step[0],100-step[0])
				for i in 2:
					var c: Vector2 = h.pos+Vector2.from_angle(deg_to_rad(20*step[0])+i*PI)*rad
					g.fx("slash",h.pos,c,32,ICE,0.09)
					for u in g.around(c,100):
						if u in seen or g.has(u,"魔免"): continue
						seen.append(u)
						g.hit(u,25+50*n,name)
						g.buff(u,"致盲",3+n,{"miss":0.6})
			)
		"A1EJ":
			for u in f.around(h.pos,99999,0): f.buff(u,name,7,{"ias":60*n})
		"A004":
			h.buffs.erase("隐身")
			projectile(f,h.pos,v,1000,GOLD,func(g,t):
				var power: int = [100,200,250,325][n-1]
				g.hit(t,power,name)
				g.disable(t,0.01)
				for u in heroes(g,t.pos,900):
					if u!=t and g.has(u,"追踪术"): g.blast(u,power,name,0,0.01,1000,GOLD)
			)
		"A07A":
			f.after(1.25-0.25*n,func(g): g.buff(h,"隐身",15+5*n))
		"A0B4":
			h.buffs.erase("隐身")
			v.buffs.erase("隐身")
			f.buff(v,"追踪术",30)
		"A03F": f.line(o,500,150,[90,170,240,300][n-1],1050,name,0,0,FIRE,250)
		"A2AI": f.blast(v,25*n,name,0,2.25+0.25*n,0,FIRE)
		"A03G":
			h.base.reach = 500
			f.buff(h,"真龙形态",60,{"speed":25})
			f.after(60,func(g):
				h.base.reach = 128
				g.refresh_commands()
			)
		"A0QP":
			var friend: Dictionary = f.ally()
			f.buff(friend,name,16)
			f.every(128,0.125,func(g):
				var mult := 0.2 if friend.hp<=0.4*friend.max_hp else 0.05
				g.heal(friend,(10+friend.base[friend.attribute]*n*mult)/8)
			)
		"A0QN":
			f.state.spear = v
			orb(f,v)
		"A0QR":
			f.buff(h,"魔免",2.5)
			leap(f,v,n,o.origin)
		"A0FW":
			warpath(f)
			projectile(f,h.pos,v,1000,NATURE,func(g,u):
				if g.has(u,"魔免"): return
				var k := mini(4,int(g.stat(u,"goo"))+1)
				g.buff(u,name,5,{"goo":k,"armor":-k*(2 if n>=3 else 1),"move":-0.2-0.03*n*k})
			)
		"A0GP":
			warpath(f)
			quills(f)
		"A2JB":
			var units: Array = f.around(p,330)
			var players := heroes(f,p,330).size()
			var creeps: int = units.size()-players
			f.buff(h,name,7,{"move":0.09*players+0.03*creeps})
			f.fx("ring",p,p,330,FIRE)
			for u in units:
				var power := 40*n+(12+2*n)*creeps+(5+15*n)*players
				f.hit(u,u.max_hp*0.25 if u.kind=="幻象" else power,name)
		"A2J2":
			var friend: Dictionary = f.ally()
			purge(friend)
			f.buff(friend,name,5,{"ias":40+20*n,"regen":20+10*n})
			if friend!=h: f.every(5,1,func(g): g.heal(friend,20+10*n))
		"A2CI":
			f.state.duel = v
			var time := 3.25+0.75*n
			for u in [v,h]:
				f.buff(u,"决斗",time)
				f.disable(u,time,"沉默",true)
			f.disable(v,time,"嘲讽",true)
			f.fx("warn",v.pos,v.pos,220,GOLD,time)
			f.after(time,func(g):
				if g.state.has("duel"): finish_duel(g,{})
			)
		"A02H":
			var dark: bool = f.night or f.has(h,"夜幕降临")
			f.blast(v,[90,160,255,335][n-1],name,0,0.01,0,DARK)
			slow(f,v,name,4 if dark else 2,0.5,35)
		"A08E":
			var dark: bool = f.night or f.has(h,"夜幕降临")
			if not f.has(v,"魔免"):
				f.disable(v,4+n if dark else 3,"沉默")
				f.buff(v,name,4+n if dark else 3,{"miss":0.5 if dark else 0.1})
		"A03K":
			f.buff(h,name,50)
			pulse(f)
		"AHtb":
			projectile(f,h.pos,v,1000,FIRE,func(g,u):
				if g.has(u,"魔免"): return
				g.hit(u,50*n,name)
				g.disable(u,2)
				g.after(2,func(b):
					slow(b,u,name,2,0.2)
					dot(b,u,2,1,[15,30,40,50][n-1],name)
				)
			)
		"A1P8": rush(f,v,n)
		"A30F":
			f.buff(h,"神行太保",3)
			pulse(f)
		"A0G4":
			h.pos = v.pos+o.dir*90
			h.dir = -o.dir
			for u in (f.around(v.pos,250) if f.scepter else [v]):
				f.hit(u,50+100*n,name)
				bash(f,u)
		"A0Z4":
			f.buff(h,name,10.5)
			f.every(15,0.7,func(g):
				if not g.alive(h): return
				var t := random_unit(g,g.around(h.pos,275))
				if not t.is_empty(): g.blast(t,20*n,name,0,0.1,0,FIRE)
			)
		"A0Z5":
			f.state.cogs = []
			for i in 8:
				var at: Vector2 = h.pos+Vector2.from_angle(TAU*i/8.0)*215
				var cog := ward(f,"齿轮",at,3 if n==4 else 2,0,4+n)
				cog.charged = true
				cog.center = h.pos
				cog.barrier = 84.0
				f.state.cogs.append(cog)
		"A0Z6":
			var travel: float = o.origin.distance_to(p)/1500.0
			f.fx("shot",h.pos,p,30,FIRE,travel)
			timed_area(f,p,travel,575,name,40+40*n,0,FIRE)
			f.after(travel,func(g): g.fx("warn",p,p,575,GOLD,10))
		"A0Z8":
			walk_line(f,h.pos,o.dir,o.reach,125,4000,GOLD,func(g,u,_q):
				var from: Vector2 = h.pos
				var goal: Vector2 = u.pos+u.pos.direction_to(h.pos)*70
				var flight := from.distance_to(goal)/4000
				shift(g,h,goal,flight)
				var targets: Array = g.around(from,from.distance_to(u.pos)+175)
				for t in targets:
					var near := Geometry2D.get_closest_point_to_segment(t.pos,from,u.pos)
					if near.distance_to(t.pos)<=175:
						g.after(from.distance_to(near)/4000,func(b):
							b.hit(t,100*n,name)
							b.disable(t,0.5+0.5*n,"眩晕",true)
						)
			,true,-1)


func attack(f,source: Dictionary,v: Dictionary,value: float) -> float:
	if source!=f.hero: return value
	var n: int = f.ranks[1]
	match f.code:
		"Naka":
			if n and f.remaining("A1IQ")==0:
				value *= 1.25+0.25*n
				f.cooldowns.A1IQ = f.clock+14-2*n
				slow(f,v,"忍术",3,0.25,25)
			if f.has(source,"隐身"):
				value += 30*f.ranks[2]
				source.buffs.erase("隐身")
		"NC00":
			if f.ranks[2]: value = crit(f,source,value,15,1+0.5*f.ranks[2])
		"Hlgr":
			if f.has(source,"真龙形态") and f.ranks[3]>=2:
				for t in f.around(v.pos,300):
					if t==v: continue
					var d: float = t.pos.distance_to(v.pos)
					f.blast(t,value*(1.0 if d<=50 else (0.75 if d<=150 else 0.5)),"龙息溅射",1,0,1000,FIRE)
					if f.ranks[3]==3: slow(f,t,"冰霜吐息",3,0.3,30)
	return value


func landed(f,source: Dictionary,v: Dictionary,amount: float) -> void:
	var h: Dictionary = f.hero
	var n: int = f.ranks[2]
	if f.code=="NC00" and source.team==0 and f.ranks[1] and f.alive(h) and h.pos.distance_to(source.pos)<=900:
		f.heal(source,amount*(0.1+0.05*f.ranks[1]))
	if f.code=="E02K" and v==h and n and f.remaining("A2EY")==0 and roll(f,14+2*n):
		f.cooldowns.A2EY = f.clock+0.9
		var near: Dictionary = f.nearest(h.pos,1,h.base.reach+60)
		if f.alive(near):
			var before: float = near.hp
			f.strike(h,near,0,false)
			f.heal(h,(before-near.hp)*0.2*n)
	if source!=h: return
	match f.code:
		"N016":
			if n:
				h.combo = mini(4,h.get("combo",0)+1) if f.state.get("last_foe",{})==v else 0
				f.state.last_foe = v
				f.buff(h,"热血战魂",99999,{"ias":(10+6*n)*h.combo})
			if f.has(h,"近战形态"):
				roll_stun(f,v,10,10+10*f.ranks[0],0.4+0.4*f.ranks[0],"狂战士之怒")
		"Hlgr":
			if f.has(h,"真龙形态"):
				if f.ranks[3]==1:
					if not f.has(v,"腐蚀吐息"):
						f.every(12,1,func(g):
							if g.has(v,"腐蚀吐息"): g.hit(v,20,"腐蚀吐息")
						)
					f.buff(v,"腐蚀吐息",5.01)
				if f.ranks[3]==3: slow(f,v,"冰霜吐息",3,0.3,30)
		"H00Q":
			if f.state.get("spear",{})==v:
				f.state.erase("spear")
				h.hp = maxf(h.hp-15,1) if h.hp>0 else 0
				dot(f,v,8,1,5*f.ranks[1],"沸血之矛")
		"O00J":
			if n and f.remaining("bash")==0 and roll(f,17): bash(f,v)


func incoming(f,v:Dictionary,value:float,source:Dictionary,_kind:int) -> float:
	if v.has("barrier"): return 1.0
	var n: int = f.ranks[2]
	if f.code=="H008" and v==f.hero and source.team==1 and n:
		var angle := absf(rad_to_deg((-v.dir).angle_to(v.pos.direction_to(source.pos))))
		if angle<=70:
			value *= 1.0-0.08*(1+n)
			f.state.back = f.state.get("back",0.0)+value
			if f.state.back>250:
				f.state.back = 0.0
				quills(f)
		elif angle<=110: value *= 1.0-0.04*(1+n)
	return value


func death(f,v:Dictionary,_source:Dictionary) -> void:
	var h: Dictionary = f.hero
	var n: int = f.ranks[3]
	match f.code:
		"Naka":
			if f.has(v,"追踪术"):
				h.gold = h.get("gold",0)+125+75*n
				f.note("追踪奖励   +%d 金币" % (125+75*n),GOLD)
				for u in heroes(f,v.pos,900,0):
					if u!=h: u.gold = u.get("gold",0)+50*n
		"E02K":
			if f.state.has("duel") and v in [f.state.duel,h]:
				finish_duel(f,h if v!=h else f.state.duel)
		"NC00":
			if v!=h or not n or h.mp<160 or f.remaining("A01Y")>0: return
			f.stop()
			h.mp -= 160
			f.cooldowns.A01Y = f.clock+360-100*n
			for u in f.around(h.pos,900): slow(f,u,"重生减速",5,0.75,75)
			f.fx("warn",h.pos,h.pos,180,NATURE,3)
			f.after(3,func(g):
				h.buffs.clear()
				h.hp = h.max_hp
				h.mp = h.max_mp
				g.note("骷髅王重生",NATURE)
			)
