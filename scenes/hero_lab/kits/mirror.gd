extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	if f.code=="O00P":
		var n: int = f.ranks[2]
		if n:
			attribute(f.hero,"str",2+n)
			attribute(f.hero,"agi",2+n)
	if f.code=="N0MK": f.state.body = f.hero


func allow(f,o:Dictionary) -> bool:
	if o.id in ["A0G8","A07Q"] and (not o.victim.player or o.victim==f.hero):
		return f.fail("请选择其他英雄")
	if o.id=="A0GC" and not f.alive(f.state.get("image",{})): return f.fail("复制体已消失")
	return true


func pulse(f) -> void:
	var h: Dictionary = f.hero
	match f.code:
		"O00P":
			if f.state.has("image") and not f.alive(f.state.image):
				f.state.erase("image")
				f.refresh_commands()
		"HC49":
			if f.has(h,"海妖之歌"):
				for v in f.around(h.pos,1250):
					if f.has(v,"魔免"): continue
					f.buff(v,"睡眠",0.2)
					f.buff(v,"无敌",0.2)
		"Ogrh":
			var n: int = f.ranks[2]
			if n and f.action.get("kind","")=="attack" and not f.action.has("release") and not f.remaining("A0YK"):
				var dist: float = h.pos.distance_to(f.action.victim.pos)
				if dist>h.base.reach and dist<=500+100*n:
					f.buff(h,"幻影冲锋",2,{"speed":700,"uncapped":1})
					f.cooldowns.A0YK = f.clock+20-4*n
			if f.action.get("kind","")!="attack" or f.action.has("release"): h.buffs.erase("幻影冲锋")
		"N0MK":
			if f.state.has("double") and not f.alive(f.state.double):
				if h!=f.state.body: switch_body(f,false)
				f.state.erase("double")
				f.refresh_commands()


static func morph(f,id:String) -> void:
	var h: Dictionary = f.hero
	if f.state.get("mode","")==id:
		f.state.erase("mode")
		h.buffs.erase("转敏捷")
		h.buffs.erase("转力量")
		return
	f.state.mode = id
	var n: int = f.ranks[2]
	var rate := 0.2 if n==4 else 1.0/n
	f.state.morph_id = 1+f.state.get("morph_id",0)
	h.buffs.erase("转敏捷")
	h.buffs.erase("转力量")
	f.buff(h,"转敏捷" if id=="A0KX" else "转力量",99999)
	morph_step(f,id,rate,f.state.morph_id)


static func morph_step(f,id:String,rate:float,token:int) -> void:
	if f.state.get("mode","")!=id or f.state.morph_id!=token: return
	var h: Dictionary = f.hero
	var key := "str" if id=="A0KX" else "agi"
	if h.base[key]<=2 or h.mp<30*rate or not f.alive(h):
		morph(f,id)
		f.refresh_commands()
		return
	drain(h,30*rate)
	attribute(h,key,-2)
	attribute(h,"agi" if key=="str" else "str",2)
	f.after(rate,func(g): morph_step(g,id,rate,token))


static func illusions(f,at:Vector2,r:float) -> Array:
	var out := []
	for u in f.around(at,r,0):
		if u.kind=="幻象" and u.code==f.code: out.append(u)
	return out


static func copy_unit(f,v:Dictionary,duration:float,out:float,taken:float,offset:Vector2) -> Dictionary:
	var u := clone(f,"幻象",v.pos+offset,duration,out,taken)
	u.code = v.code
	u.base = v.base.duplicate()
	u.max_hp = v.max_hp
	u.hp = v.hp
	u.mp = v.mp
	u.max_mp = v.max_mp
	u.armor = v.armor
	return u


static func rampage(f,count:int,duration:float,out:float,taken:float) -> void:
	purge(f.hero)
	f.buff(f.hero,"无敌",0.3)
	for u in illusions(f,f.hero.pos,99999): u.hp = 0
	f.after(0.3,func(g):
		for i in count:
			var pos: Vector2 = g.hero.pos+Vector2.from_angle(TAU*i/count)*120
			clone(g,"幻象",pos,duration,out,taken)
	)


static func snake(f,origin:Vector2,v:Dictionary,seen:Array,n:int,amount:float) -> void:
	projectile(f,origin,v,750,NATURE,func(g,u):
		var index := seen.size()
		seen.append(u)
		var gain := amount+drain(u,5+15*n+index*0.25*(10+10*n))
		var power := (40+40*n)*(1+0.25*index)
		g.hit(u,power,"秘术异蛇",2 if g.has(u,"石化") else 0)
		var next: Dictionary = g.nearest(u.pos,1,475,seen)
		if seen.size()>=n+2 or next.is_empty():
			projectile(g,u.pos,g.hero,1000,ICE,func(b,h): b.heal(h,gain,true))
		else:
			snake(g,u.pos,next,seen,n,gain)
	)


static func transform(f,u:Dictionary,n:int,time:float) -> void:
	var reach: int = u.base.reach
	u.base.reach = 550
	f.buff(u,"变身",time,{"dmg":20*n,"speed":-20})
	f.after(time,func(_g): u.base.reach = reach)


static func switch_body(f,to_clone:bool) -> void:
	f.stop()
	f.hero.auto = true
	if to_clone:
		f.state.main_cd = f.cooldowns
		f.cooldowns = f.state.get("other_cd",{})
		f.hero = f.state.double
		f.note("当前操控 · 风暴分身",ICE)
	else:
		f.state.other_cd = f.cooldowns
		f.cooldowns = f.state.main_cd
		f.hero = f.state.body
		f.note("当前操控 · 本体",GOLD)
	f.hero.auto = false


static func detonate(f,u:Dictionary) -> void:
	if not u.has("poison_layers"): return
	var layers: int = u.poison_layers
	u.erase("poison_layers")
	u.buffs.erase("暗影剧毒")
	var power: float = (5+f.ranks[2]*15)*pow(2,mini(layers,5)-1)+50*maxi(0,layers-5)
	f.hit(u,power,"剧毒引爆")


static func second(s:Dictionary,id:String,label:String,key:String,cost:=0) -> void:
	s.id = id
	s.label = label
	s.key = key
	s.target = "self"
	s.reach = 0
	s.cost = cost
	s.cd = 0
	s.point = 0



func commands(f,s: Array) -> void:
	match f.code:
		"O00P":
			setup(s,"gusb",[
				"化作波浪冲向指定位置，穿过沿途单位并造成魔法伤害。",
				"按敏捷和力量比例决定伤害、击退与眩晕。",
				"被动增加力量和敏捷。按 D 转敏捷、F 转力量，再按同键关闭。",
				"复制其他英雄，复制体输出一半伤害。再次使用传送至复制体并替代它。"])
		"HC49":
			setup(s,"suss",[
				"短暂消失、驱散，并制造三个持续 30 秒的镜像。",
				"向敌人撒网，穿透魔免，限制移动 2 至 5 秒。",
				"本体和镜像同时冲刷附近敌人，各目标只受一次伤害和减甲。",
				"令周围非魔免敌人睡眠并免受伤害，持续 7 秒，可提前结束。"])
		"Ogrh":
			setup(s,"ugss",[
				"减速并伤害目标，长矛落点生成一名短暂的幻象。",
				"自己与附近幻象消失一秒，在落点打乱站位并增加两种幻象。",
				"在规定距离内发出攻击命令，会快速冲向敌人，内置冷却随等级降低。",
				"本体与幻象攻击时均可能分裂，最多同时存在十个分身。"])
		"H00V":
			setup(s,"suss",[
				"切换多重射击，每次射出 2 至 5 支箭，伤害为 80%。",
				"在敌人间弹跳，逐次提高伤害和偷取量，最后携带魔法返回。",
				"消耗魔法抵消 60% 伤害，每点魔法抵消 1.6 至 2.5 伤害。",
				"面向自己的敌人减速，累计注视 2 秒后石化 3 秒，法术免伤，物理易伤。"])
		"Eevi":
			setup(s,"ussb",[
				"复制一个无敌倒影持续攻击目标，减速 60%。",
				"制造一个镜像，持续 32 秒，变身时也会转为远程。",
				"变成远程恶魔并提高攻击力，持续 40 至 52 秒。",
				"与另一名英雄交换当前生命百分比，每人至少保留 20%。"])
		"U00A":
			setup(s,"uuss",[
				"发出混乱之箭，伤害和眩晕时长在对应等级范围内变化。",
				"把自身、附近幻象和目标拉至同一位置，强化下一击。",
				"每次攻击有 10% 几率造成 1.5 至 3 倍伤害。",
				"制造 1 至 3 名全额输出的幻象，有一半机会多生成一名。"])
		"N0MK":
			setup(s,"uggs",[
				"侵扰目标 6 秒，附近 225 范围没有其他同伴才会受到减速和伤害。",
				"令范围内友军获得 100% 闪避与攻速提升。",
				"怨灵 3 秒后激活，寻找附近敌人并追击爆炸。",
				"召唤可独立施法的分身 20 秒。按第五格切换操作，分身可按大招键切回本体。"])
		"E02H":
			setup(s,"bggu",[
				"禁锢 2.5 秒，结束时出现两名由你控制的目标幻象。",
				"区域内随机一名敌人受到的伤害放大，持续 12 秒。",
				"沿直线叠毒，持续十秒，可提前引爆，前五层逐次翻倍。",
				"清除增益并减速，结束后造成伤害。神杖增加储存次数。"])
	match f.code:
		"O00P":
			var n: int = f.ranks[2]
			second(s[2],"A0KX","停止转敏" if f.has(f.hero,"转敏捷") else "转敏捷","D")
			if n:
				f.extra("A0KW","停止转力" if f.has(f.hero,"转力量") else "转力量","F",n,0,0)
				s[-1].target = "self"
				s[-1].tip = "持续将敏捷转换成力量，再按一次停止。"
			if f.state.has("image"): second(s[3],"A0GC","取代复制体","R",150)
		"HC49":
			if f.has(f.hero,"海妖之歌"): second(s[3],"A24E","结束歌唱","G")
		"H00V":
			s[0].point = 0
			s[2].point = 0
		"N0MK":
			if f.state.has("double"):
				if f.hero==f.state.body:
					f.extra("to_double","操控分身","F2",1,0,0)
					s[-1].target = "self"
					s[-1].tip = "分身独立计算冷却和魔法，再按大招键切回。"
				else:
					second(s[3],"to_body","回到本体","D")
		"E02H":
			if f.scepter:
				stock(f,s[3],3)
			else: s[3].cd = 50
			if f.ranks[2]:
				f.extra("A1S9","释放剧毒","E",f.ranks[2],0,1)
				s[-1].target = "self"
				s[-1].tip = "提前结算所有目标的暗影剧毒层数。"

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A0FN":
			var distance: float = h.pos.distance_to(p)
			f.buff(h,"无敌",distance/1250)
			shift(f,h,p,distance/1250)
			f.line(o,distance,255,25+75*n,1250,name,0,0,ICE)
		"A0G6":
			var agi := clampf(float(h.base.agi)/h.base.str-0.5,0,1)
			var power: float = 20*n+lerpf(0.25,0.5*n,agi)*h.base.agi
			var strength := clampf(float(h.base.str)/h.base.agi-0.5,0,1)
			projectile(f,h.pos,v,1150,ICE,func(g,u):
				if g.has(u,"魔免"): return
				g.hit(u,power,name)
				g.disable(u,0.25+strength*n)
				shift(g,u,u.pos+o.dir*(100+strength*200),0.3)
			)
		"A0KX","A0KW": morph(f,o.id)
		"A0G8":
			f.state.image = copy_unit(f,v,15+15*n,0.5,1,Vector2(0,110))
		"A0GC":
			var old: Vector2 = h.pos
			h.pos = f.state.image.pos
			f.state.image.hp = 0
			f.state.erase("image")
			f.fx("wave",old,h.pos,150,ICE)
		"A063": rampage(f,3,30,0.15+0.05*n,7-n)
		"A24D":
			projectile(f,h.pos,v,1500,NATURE,func(g,u): g.disable(u,1+n,"缠绕",true))
		"A2KU":
			var seen := []
			for source in [h]+illusions(f,h.pos,99999):
				f.fx("ring",source.pos,source.pos,320,ICE)
				for t in f.around(source.pos,320):
					if t in seen or f.has(t,"魔免"): continue
					seen.append(t)
					f.hit(t,100+30*n,name)
					f.buff(t,name,8,{"armor":-1-n})
		"A07U":
			f.buff(h,name,7)
			pulse(f)
			f.after(7,func(g): g.refresh_commands())
		"A24E":
			h.buffs.erase("海妖之歌")
			for u in f.around(h.pos,1250):
				u.buffs.erase("睡眠")
				u.buffs.erase("无敌")
		"A10D":
			projectile(f,h.pos,v,1000,GOLD,func(g,u):
				g.hit(u,50+50*n,name)
				slow(g,u,name,3.25,0.1*n)
				var image := clone(g,"灵魂之矛",u.pos+Vector2(0,95),2*n,0.2,4)
				image.hunt = u
			)
		"A30C":
			var troop: Array = [h]+illusions(f,h.pos,900)
			for unit in troop:
				purge(unit)
				f.buff(unit,"无敌",1)
				f.disable(unit,1,"冻结",true)
			f.after(1,func(g):
				troop.append(clone(g,"幻象",p,8,0,1))
				troop.append(clone(g,"幻象",p,8,0.2,6))
				var angle: float = g.random.randf_range(0,TAU)
				for i in troop.size():
					troop[i].pos = p+Vector2.from_angle(angle+i*TAU/troop.size())*130
			)
		"A1C0": on_off(f,name,{"attack":-0.20})
		"A0G2": snake(f,h.pos,v,[],n,0.0)
		"A0MP": on_off(f,name)
		"A1AT":
			var faced := {}
			f.buff(h,name,6)
			f.every(60,0.1,func(g):
				for u in g.around(h.pos,1000):
					if u.dir.dot(u.pos.direction_to(h.pos))<0.5: continue
					var idx: int = g.units.find(u)
					faced[idx] = faced.get(idx,0)+1
					if faced[idx]>20: continue
					slow(g,u,name,0.2,0.5,50)
					if faced[idx]==20:
						if u.kind=="幻象": g.hit(u,u.hp,"石化",3)
						g.disable(u,3,"冻结",true)
						g.buff(u,"石化",3,{"resist":1.0})
			)
		"A2KZ":
			var time := 1.5+n
			var image := copy_unit(f,v,time,0.3+0.1*n,1,Vector2(45,0))
			f.buff(image,"无敌",time)
			image.hunt = v
			slow(f,v,name,time,0.6,60)
		"A0H4":
			var image := clone(f,name,h.pos+Vector2(0,95),32,0.2+0.1*n,3)
			if f.has(h,"变身"):
				image.base.reach = 128
				transform(f,image,f.ranks[2],h.buffs["变身"].until-f.clock)
		"A1RI":
			for u in [h]+illusions(f,h.pos,900): transform(f,u,n,36+4*n)
		"A07Q":
			var percent: float = maxf(0.2,h.hp/h.max_hp)
			h.hp = maxf(0.2,v.hp/v.max_hp)*h.max_hp
			v.hp = percent*v.max_hp
			f.fx("bolt",h.pos,v.pos,24,BLOOD)
			f.note("灵魂隔断 · 当前生命 %.0f%% / %.0f%%" % [100*h.hp/h.max_hp,100*percent],BLOOD)
		"A055":
			var part: float = f.random.randf()
			var time := lerpf(2 if n==4 else 1,mini(4,1+n),part)
			var power := lerpf(175+25*n,[1,50,75,100][n-1],part)
			f.blast(v,power,name,0,time,1000,FIRE)
		"A0RW":
			var center: Vector2 = h.pos.lerp(v.pos,f.random.randf_range(0.3,0.8))
			var troop: Array = [h]+illusions(f,h.pos,1400)
			v.pos = center+o.dir*50
			for i in troop.size():
				troop[i].pos = center-o.dir.rotated(TAU*i/troop.size())*75
				f.buff(troop[i],name,1.5,{"dmg":40+20*n})
			f.strike(h,v)
		"A03O": rampage(f,n+int(roll(f,50)),42,1,2)
		"A2M1":
			f.every(12,0.5,func(g):
				if g.alive(v) and g.around(v.pos,225).size()==1:
					slow(g,v,name,0.55,0.5)
					g.hit(v,7.5*n,name,0,h)
			,0)
		"A2LM":
			f.fx("zone",p,p,275,ICE,3+0.5*n)
			f.every(30+5*n,0.1,func(g):
				for u in heroes(g,p,275,0):
					g.buff(u,name,0.2,{"evade":1,"ias":40+10*n})
			,0)
		"A2LL":
			f.fx("warn",p,p,375,ICE,3)
			var sent := [false]
			f.every(100,0.5,func(g):
				if sent[0]: return
				var u: Dictionary = g.nearest(p,1,375)
				if not u.is_empty():
					sent[0] = true
					projectile(g,p,u,400,ICE,func(b,t): b.hit(t,100+50*n,name,0,h))
			,3)
		"A2M0":
			var paid := 0.45-0.15*n
			h.hp *= 1-paid
			h.mp *= 1-paid
			var actor := clone(f,"风暴分身",h.pos+Vector2(0,140),20,1,1)
			actor.player = true
			actor.attribute = h.attribute
			f.state.double = actor
			f.state.other_cd = {}
		"to_double": switch_body(f,true)
		"to_body": switch_body(f,false)
		"A1S8":
			f.disable(v,2.5,"禁锢")
			f.after(2.5,func(g):
				if g.alive(v):
					for i in [-1,1]: copy_unit(g,v,4+n,0.2+0.1*n,1.5,Vector2(0,110*i))
			)
		"A1SB":
			var target := random_unit(f,f.around(p,450))
			if not target.is_empty() and not f.has(target,"魔免"): f.buff(target,name,12,{"taken":0.1+0.1*n})
		"A1S4":
			walk_line(f,o.origin,o.dir,1500,190,1000,DARK,func(g,u,_pt):
				if g.has(u,"魔免"): return
				g.hit(u,50,name)
				u.poison_layers = u.get("poison_layers",0)+1
				u.poison_stamp = g.clock
				var token: float = g.clock
				g.buff(u,name,10,{"stacks":u.poison_layers})
				g.after(10,func(b):
					if u.poison_stamp==token: detonate(b,u)
				)
			)
		"A1S9":
			for u in f.units: detonate(f,u)
		"A2XI":
			if f.scepter: consume_charge(f,o.skill,3,40)
			for tag in v.buffs.keys():
				if tag not in ["暗影剧毒","灵魂猎手","魔免"]: v.buffs.erase(tag)
			f.buff(v,name,5,{"move":-1})
			f.after(2,func(g): g.buff(v,name,3,{"move":-0.5}))
			f.after(5,func(g): g.hit(v,100+100*n,name))


func attack(f,source:Dictionary,v:Dictionary,value:float) -> float:
	if f.code=="U00A" and source.team==0:
		source.buffs.erase("实相裂隙")
		if f.ranks[2]: return crit(f,source,value,10,1+0.5*f.ranks[2])
	if f.code=="H00V" and source==f.hero and f.has(source,"分裂箭"):
		arrows(f,source,v,source.base.reach+100,f.ranks[0])
	return value


func landed(f,source:Dictionary,v:Dictionary,_amount:float) -> void:
	if f.code!="Ogrh" or source.team!=0 or not f.ranks[3]: return
	var n: int = f.ranks[3]
	if illusions(f,f.hero.pos,99999).size()>=4+2*n: return
	var main: bool = source==f.hero
	if roll(f,35+5*n if main else 8):
		var at: Vector2 = v.pos+Vector2.from_angle(f.random.randf_range(0,TAU))*100
		clone(f,"并列",at,8 if main else 4,0.16,4)


func incoming(f,v:Dictionary,value:float,_source:Dictionary,kind:int) -> float:
	if f.code=="H00V":
		if v==f.hero and f.has(v,"魔法护盾"):
			var rate: float = 1.3+0.3*f.ranks[2]
			value -= drain(v,value*0.6/rate)*rate
			if v.mp<=0: v.buffs.erase("魔法护盾")
		if kind==1 and f.has(v,"石化"):
			value *= 1.2+0.1*f.ranks[3]
	return value
