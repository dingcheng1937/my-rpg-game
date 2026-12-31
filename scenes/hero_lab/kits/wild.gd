extends "res://scenes/hero_lab/kits/kit.gd"

func start(f) -> void:
	match f.code:
		"Emns": lay_trees(f)
		"H00A","Emoo":
			if creep(f,1,f.dummy.pos).is_empty(): bench_creep(f,1)
		"Npbm":
			f.state.last_attack = -100.0
			if f.ranks[2]: f.buff(f.hero,"醉拳",99999,{"evade":0.05+0.05*f.ranks[2]})
		"N01O": f.state.bear = {}
	pulse(f)


func pulse(f) -> void:
	match f.code:
		"H00D":
			if f.ranks[1]: aura(f,"野性之心",900,{"ias":5+10*f.ranks[1]})
		"N01O":
			var b: Dictionary = f.state.bear
			if f.alive(b) and b.pos.distance_to(f.hero.pos)>1100: f.buff(b,"缴械",0.12)
		"Npbm":
			if f.state.has("split"):
				var alive := false
				for u in f.state.split:
					if f.alive(u): alive = true
				if not alive: reunite(f)


func allow(f,o:Dictionary) -> bool:
	match o.id:
		"A0A5":
			if f.alive(f.state.bear): return f.fail("熊灵已经在场")
		"AEfn":
			if tree_near(f,o.point,375)==Vector2.INF: return f.fail("选择树木，或先用发芽")
		"A28T": return fodder(f,o,1)
		"A2MC":
			if o.victim==f.hero and controlled(f).is_empty(): return f.fail("请先召集或选中一名友军")
		"A0AG":
			if f.has(f.hero,"变身中"): return f.fail("正在切换形态")
	if f.state.has("split"):
		var u: Dictionary = f.state.split[0 if o.id in ["A06M","ACtb"] else 1]
		if not f.alive(u): return f.fail("对应的元素已阵亡")
	return true


static func bear_form(f,n:int) -> void:
	var h: Dictionary = f.hero
	if not f.alive(h): return
	var change: int = [250,400,600][n-1]+100*int(f.ranks[2])
	var pct: float = h.hp/h.max_hp
	if f.has(h,"真实形态"):
		h.buffs.erase("真实形态")
		h.max_hp -= change
		h.base.bat = f.state.bat
	else:
		f.state.bat = h.base.bat
		h.base.bat = [1.6,1.5,1.4][n-1]
		h.max_hp += change
		f.buff(h,"真实形态",99999,{"reach":128-h.base.reach,"armor":2+2*n,"speed":-45})
	h.hp = h.max_hp*pct
	f.refresh_commands()


static func wrath(f,v:Dictionary,dmg:float,count:int,seen:Array) -> void:
	if count<1 or not f.alive(v): return
	seen.append(v)
	f.fx("bolt",v.pos+Vector2(0,-340),v.pos,55,NATURE)
	f.hit(v,dmg,"自然之怒")
	var next: Dictionary = f.nearest(v.pos,1,99999,seen)
	if not next.is_empty(): f.after(0.25,func(g): wrath(g,next,dmg*1.07,count-1,seen))


static func stomp(f,at:Vector2,n:int) -> void:
	if n<=0: return
	f.area(at,400,[100,175,250,300][n-1],"雷霆一击",0,0,GOLD)
	for u in f.around(at,400): slow(f,u,"雷霆一击",4 if u.player else 8,0.15+0.1*n,15+10*n)


static func mist(f,at:Vector2,n:int) -> void:
	if n<=0: return
	f.fx("ring",at,at,200,GOLD)
	for enemy in f.around(at,200):
		if not f.has(enemy,"魔免"):
			f.buff(enemy,"醉酒云雾",8,{"move":-0.1-0.04*n,"miss":0.35+0.1*n})


static func split(f,n:int) -> void:
	var h: Dictionary = f.hero
	var secs := 13+2*n
	var earth := companion(f,"大地",h.pos+Vector2(115,0),600+800*n, [35,75,159][n-1],[45,85,171][n-1],secs+1,128,1.35,3*n+2,325)
	var storm := companion(f,"狂风",h.pos+Vector2(-80,-105),400+500*n,[35,75,159][n-1],[45,85,171][n-1],secs+1,500,1.35,2*n,350)
	var fire := companion(f,"烈火",h.pos+Vector2(-80,105),1200,[72,114,144][n-1],[82,124,156][n-1],secs+1,128,1.35,0,522)
	f.state.split = [earth,storm,fire]
	f.buff(earth,"魔免",secs)
	f.buff(h,"无敌",secs)
	f.buff(h,"禁锢",secs)
	f.buff(h,"元素分离",secs)
	f.every(secs,1,func(g):
		if g.alive(fire): g.area(fire.pos,220,15*n,"永久献祭",0,0,FIRE)
	)
	f.after(secs,func(g): reunite(g))


static func reunite(f) -> void:
	if not f.state.has("split"): return
	var found := false
	for u in f.state.split:
		if not found and f.alive(u):
			found = true
			f.hero.pos = u.pos
		u.hp = 0
	for tag in ["无敌","禁锢","元素分离"]: f.hero.buffs.erase(tag)
	if not found: f.hero.hp = 0
	f.state.erase("split")
	f.refresh_commands()


static func axes(f,o:Dictionary) -> void:
	var time := maxf(0.4,o.origin.distance_to(o.point)/1300)
	var perp: Vector2 = o.dir.orthogonal()*minf(180,o.origin.distance_to(o.point)*0.22)
	var steps := ceili(time*40)
	for sign_dir in [-1,1]:
		var blade := {"last":o.origin,"seen":[]}
		for i in range(1,steps*2+1):
			var ratio := float(i)/steps
			f.after(time*ratio,func(g):
				var advance := 1.0-absf(1.0-ratio)
				var from: Vector2 = o.origin if ratio<=1 else g.hero.pos
				var pos: Vector2 = from.lerp(o.point,advance)+perp*sign_dir*sin(ratio*PI)
				g.fx("slash",blade.last,pos,28,GOLD,0.14)
				blade.last = pos
				for u in g.around(pos,150):
					if u in blade.seen: continue
					blade.seen.append(u)
					g.hit(u,40+30*o.rank,o.name,1)
			)


func commands(f,s: Array) -> void:
	match f.code:
		"Emoo":
			setup(s,"susu",[
				"攻击魅惑魔女会被减慢攻速 4 秒。",
				"减慢英雄 5.5 秒，或转化一只小兵 80 秒。",
				"每个小精灵每秒治疗附近受伤友军 10 点，持续 10 秒。",
				"发动一次普攻，按命中时双方距离附加纯粹伤害。"])
		"N01O":
			setup(s,"ssss",[
				"召唤永久熊灵。熊灵死亡会损失最大生命的 10%。",
				"提高自己与熊灵的攻速和移速。",
				"强化熊灵基础攻击和移速，延长狂猛，增加变身生命。",
				"变成近战形态，提高生命与护甲，获得战斗嚎叫。"])
		"Emns":
			setup(s,"gggu",[
				"种下八棵树困住范围内的单位。",
				"吟唱后传送到指定地点，出手前可停止。",
				"将落点附近的树变成能作战的树人，持续 60 秒。",
				"在敌人间弹射，每跳提高 7% 伤害。"])
		"H00A":
			setup(s,"uuus",[
				"减速并增加敌人受到的伤害。",
				"对敌人造成随机纯粹伤害。传送友军用 F。",
				"劝化近战兵，获得额外生命，超出上限会替换最早一只。",
				"恢复所有友军英雄生命，并完全治愈劝化单位。"])
		"Npbm":
			setup(s,"suss",[
				"重击周围地面，同时降低移动和攻击速度。",
				"指定目标周围 200 范围内减速并增加落空率。",
				"有概率闪避与双倍暴击。长时间未攻击时下次必定暴击。",
				"分成大地、狂风与烈火。结束时只需一只存活即可重生。"])
		"H00D":
			setup(s,"gssu",[
				"两柄斧头交叉往返，每柄对同一单位至多造成一次物理伤害。",
				"提高周围 900 范围友军攻速。",
				"召唤战鹰，持续 60 秒。豪猪用 E 召唤。",
				"眩晕指定敌人并将两侧敌人推开、减速。"])
	match f.code:
		"Emoo":
			if f.scepter: s[3].reach = 740
		"N01O":
			if f.alive(f.state.bear) and f.ranks[0]>=2:
				f.extra("A0A7","熊灵回归","B",1,0,5)
				s[-1].target = "self"
				s[-1].tip = "让熊灵回到身边。受到玩家攻击后 3 秒内不可用。"
			if f.has(f.hero,"真实形态"):
				s[3].label = "恢复人形"
				f.extra("A1EC","战斗嚎叫","C",f.ranks[3],0,60)
				s[-1].target = "self"
				s[-1].tip = "提高自身与熊灵的攻击和护甲，持续 6 秒。"
		"Emns":
			s[1].point = 3.5-0.5*maxi(1,s[1].rank)
		"H00A":
			if f.scepter: s[3].cd = 30
			if f.ranks[1]:
				f.extra("A2MC","忠诚考验 · 传送","F",f.ranks[1],200,24,600,f.hero.base.cast)
				s[-1].target = "ally"
				s[-1].tip = "让队友返回起点。对自己使用则召回劝化单位。"
		"Npbm":
			if f.state.has("split"):
				for i in [0,1]:
					if f.scepter:
						s[i].free_cast = true
						s[i].cost = 0
				f.extra("ACtb","投掷巨石","T",1,0,7,99999)
				s[-1].tip = "大地投出巨石，击晕目标 2 秒。"
				s[-1].free_cast = true
				f.extra("Acyc","龙卷风","W",1,0,8,99999)
				s[-1].tip = "狂风将英雄吹起 6 秒。"
				s[-1].free_cast = true
		"H00D":
			s[2].label = "野性呼唤 · 战鹰"
			if f.ranks[2]:
				f.extra("A2U5","野性呼唤 · 豪猪","E",f.ranks[2],15,40)
				s[-1].target = "self"
				s[-1].tip = "召唤远程豪猪，攻击附带附毒减速，持续 60 秒。"
			if f.scepter:
				s[3].reach = 950
				s[3].cd = 45

func cast(f,o: Dictionary) -> void:
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var n: int = o.rank
	var p: Vector2 = o.point
	var name: String = o.name
	match o.id:
		"A0DX":
			if v.player: slow(f,v,name,5.5,0.1+0.1*n)
			else:
				convert_creep(f,v,0,0)
				v.until = f.clock+80
		"A01B":
			f.buff(h,name,10)
			f.every(10,1,func(g):
				if not g.alive(h): return
				var hurt := []
				for u in g.around(h.pos,300,0):
					if u.hp<u.max_hp: hurt.append(u)
				for i in 1+2*n:
					if hurt.is_empty(): break
					var target := random_unit(g,hurt)
					g.heal(target,10)
					if target.hp>=target.max_hp: hurt.erase(target)
				g.fx("ring",h.pos,h.pos,300,NATURE)
			)
		"A0DY":
			orb(f,v)
			f.after(h.pos.distance_to(v.pos)/1000,func(g):
				g.hit(v,minf(2500,h.pos.distance_to(v.pos))*(0.1+0.05*n),name,2)
			)
		"A0A5":
			var syn: int = f.ranks[2]*10
			var b := companion(f,"熊灵",h.pos+h.dir*125,[1400,1800,2300,2700][n-1],28+syn,38+syn,
				99999,128,1.85-0.1*n,2+n,[320,320,330,340][n-1]+syn)
			if n==4: b.resist = 0.33
			f.state.bear = b
		"A1EF":
			for u in [h,f.state.bear]: f.buff(u,name,10+10*f.ranks[2],{"move":0.05*n,"ias":10*n})
		"A0A7": f.state.bear.pos = h.pos+h.dir*90
		"A0AG":
			f.buff(h,"变身中",2)
			f.after(2,func(g): bear_form(g,n))
		"A1EC":
			for u in [h,f.state.bear]:
				if f.alive(u) and h.pos.distance_to(u.pos)<=1000: f.buff(u,name,6,{"armor":5*n,"dmg":25+25*n})
		"A21E":
			var secs := 2.25+0.75*n
			var border := []
			for i in 8: border.append(p+Vector2.from_angle(i*TAU/8)*150)
			f.state.trees.append_array(border)
			var caught: Array = f.around(p,130,-1)
			for u in caught: f.buff(u,"发芽",secs)
			f.state.sprout = {"ring":border,"caught":caught}
			f.after(secs,func(g):
				for tree in border: g.state.trees.erase(tree)
			)
		"A01O":
			f.fx("ring",h.pos,h.pos,180,NATURE)
			h.pos = p
			f.fx("ring",p,p,180,NATURE)
		"AEfn":
			for i in n+1:
				var tree := tree_near(f,p,375)
				if tree==Vector2.INF: break
				f.state.trees.erase(tree)
				companion(f,"树人",tree,550,21,23,60,100,1,0,325)
				if tree in f.state.get("sprout",{}).get("ring",[]):
					for u in f.state.sprout.caught: u.buffs.erase("发芽")
		"A1W8":
			var damage: int = ([155,210,275] if f.scepter else [140,180,225])[n-1]
			wrath(f,v,damage,18 if f.scepter else 16,[])
		"A0KM":
			if not f.has(v,"魔免"): f.buff(v,name,4+n,{"move":-0.1-0.04*n,"taken":0.1+0.04*n})
		"A0LV":
			if not f.has(v,"魔免"): f.hit(v,f.random.randi_range(50*n,100*n),name,2)
		"A28T": convert_creep(f,v,75*n,n)
		"A2MC":
			if v==h:
				for u in controlled(f): u.pos = h.pos+Vector2.from_angle(f.random.randf()*TAU)*95
			elif not v.player: v.pos = Vector2.ZERO
			else:
				f.buff(v,name,7-n)
				f.after(7-n,func(g):
					if g.alive(v): v.pos = Vector2(-140,145)
				)
		"A0LT":
			for u in f.around(h.pos,99999,0):
				if u.player: f.heal(u,100+100*n)
				elif u in controlled(f): f.heal(u,u.max_hp)
		"A06M": stomp(f,f.state.split[0].pos if f.state.has("split") else h.pos,n)
		"Acdh": mist(f,p,n)
		"A0MQ": split(f,n)
		"ACtb":
			var earth: Dictionary = f.state.split[0]
			projectile(f,earth.pos,v,1000,GOLD,func(g,t):
				g.hit(t,100,name,0,earth)
				g.disable(t,2)
			)
		"Acyc": f.disable(v,6 if v.player else 20,"吹起")
		"A0O1": axes(f,o)
		"A0OO":
			var hawk := companion(f,"战鹰",h.pos+Vector2(-80,-110),20+20*n,0,0,60,0,1,0,200+50*n)
			if n>=3: f.buff(hawk,"隐身",60)
		"A2U5":
			companion(f,"豪猪",h.pos+Vector2(80,80),100+100*n,15*n,15*n,60,550,1.25,0,350)
		"A0O2":
			f.blast(v,150+50*n,name)
			f.disable(v,2.5+0.5*n,"眩晕",true)
			f.fx("strip",o.origin,p,230,GOLD,0.6)
			for u in f.around(o.origin,1350):
				if u==v: continue
				var center := Geometry2D.get_closest_point_to_segment(u.pos,o.origin,p)
				if u.pos.distance_to(center)>325: continue
				var side: Vector2 = center.direction_to(u.pos)
				if side==Vector2.ZERO: side = o.dir.orthogonal()
				shift(f,u,u.pos+side*300,0.4)
				f.hit(u,150+50*n,name)
				slow(f,u,name,1+n,0.5,50)


func attack(f,source:Dictionary,_v:Dictionary,value:float) -> float:
	var n: int = f.ranks[2]
	if f.code=="Npbm" and n and (source==f.hero or source.name=="烈火" and f.scepter):
		var chance := 100 if f.clock-f.state.last_attack>=18-2*n else 5+5*n
		f.state.last_attack = f.clock
		return crit(f,source,value,chance,2)
	return value


func landed(f,source:Dictionary,v:Dictionary,_amount:float) -> void:
	if f.code=="Emoo" and v==f.hero and f.ranks[0]: f.buff(source,"不可侵犯",4,{"ias":-30*f.ranks[0]})
	if source.get("master",{})!=f.hero: return
	if f.code=="H00D" and source.name=="豪猪": slow(f,v,"毒刺",3,0.1*f.ranks[2],10*f.ranks[2])
	if f.code=="N01O" and f.ranks[0]>=3 and source==f.state.bear and f.remaining("缠绕")==0 and roll(f,20):
		f.cooldowns["缠绕"] = f.clock+5
		f.buff(v,"缠绕",3)
		dot(f,v,6,0.5,30,"缠绕",1)


func hit(f,v:Dictionary,_amount:float,source:Dictionary,_kind:int,_label:String) -> void:
	if f.code=="N01O" and v==f.state.bear and source.player:
		f.cooldowns.A0A7 = maxf(f.clock+3,f.cooldowns.get("A0A7",0))


func death(f,v:Dictionary,_source:Dictionary) -> void:
	if f.code=="N01O" and v==f.state.bear:
		f.hit(f.hero,f.hero.max_hp*0.1,"熊灵反噬",3,v)
		f.refresh_commands()
	if f.code=="Npbm" and f.state.has("split") and v in f.state.split: f.refresh_commands()
