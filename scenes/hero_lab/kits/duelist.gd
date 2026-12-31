extends "res://scenes/hero_lab/kits/kit.gd"


func start(f) -> void:
	var n: int = f.ranks[2]
	if not n: return
	match f.code:
		"Edem": f.buff(f.hero,"法术护盾",99999,{"resist":0.75*(0.18+0.08*n)})
		"Ewar": f.buff(f.hero,"模糊",99999,{"evade":0.1+n*0.1})
		"Hjai":
			for u in f.around(f.hero.pos,99999,0):
				f.buff(u,"辉煌光环",99999,{"mana":(0.5+0.5*n)*(2 if u==f.hero else 1)})


func commands(f,s: Array) -> void:
	match f.code:
		"Edem":
			setup(s,"sgsu",[
				"每击削减 28 至 64 点魔法，削减量的 60% 转为物理伤害。",
				"向落点瞬移，最大距离随等级提升。左键点地选择位置。",
				"额外降低 26% 至 50% 魔法伤害，与英雄自带魔抗乘算。",
				"按目标缺失的魔法值伤害其周围单位。先普攻削蓝再施放。"])
		"Ewar":
			setup(s,"uuss",[
				"投掷飞刃，英雄承受一半纯粹伤害。减速 50%，能触发恩赐解脱。",
				"闪到目标身旁，3 秒内对其攻击获得 130 攻速。",
				"获得 20% 至 50% 闪避。可开靶反击测试。",
				"普攻和窒息之刃有 15% 几率暴击，倍率为 2.3、3.4、4.5。"])
		"Huth":
			setup(s,"ssss",[
				"重击地面，伤害 385 范围并减速 4 秒。",
				"提高 400 攻速。最多强化 3 至 6 次普攻，15 秒后失效。",
				"连续攻击同一单位可叠加伤害，每层 15 至 30 点，持续 15 秒。",
				"持续 15 秒，按当前生命的 5% 至 7% 增加攻击力。"])
		"Hjai":
			setup(s,"guss",[
				"冰爆打击 400 范围，降低移速和攻速，持续 3.5 至 5 秒。",
				"目标无法移动或攻击，每 0.5 秒受伤 50。普通单位持续 10 秒。",
				"友军每秒多恢复 1 至 2.5 魔法，自己双倍。",
				"持续施法 10 秒，轮流在四个方向降下冰爆。神杖提高伤害和减速。"])


func cast(f,o: Dictionary) -> void:
	var n: int = o.rank
	var h: Dictionary = f.hero
	var v: Dictionary = o.victim
	var name: String = o.name
	match o.id:
		"AEbl":
			h.pos = o.origin.move_toward(o.point,925+75*n)
			f.fx("cast",h.pos,h.pos,95,DARK)
		"A2WE":
			f.disable(v,0.1*n,"眩晕",true)
			f.area(v.pos,525,(0.35+0.25*n)*(v.max_mp-v.mp),name,0,0,DARK)
		"A0YM":
			var travel: float = o.origin.distance_to(v.pos)/1200
			f.fx("shot",o.origin,v.pos,20,DARK,travel)
			f.after(travel,func(g):
				if g.has(v,"魔免"): return
				var power := (20+40*n)*(0.5 if v.player else 1.0)
				if g.ranks[3]: power = crit(g,h,power,15,1.2+1.1*g.ranks[3])
				g.hit(v,power,name,2)
				slow(g,v,name,n,0.5)
			)
		"A0PL":
			h.pos = v.pos-o.dir*70
			f.fx("cast",h.pos,h.pos,85,DARK)
			f.state.focus = v
			f.buff(h,name,3,{"ias":130})
		"A03Y":
			f.area(h.pos,385,40+50*n,name,0,0,GOLD)
			for u in f.around(h.pos,385): slow(f,u,name,4,0.15+0.1*n)
		"A1P9":
			f.buff(h,name,15,{"ias":400})
			f.state.left = 2+n
		"A0LC":
			f.buff(h,name,15)
			pulse(f)
		"A1E9":
			f.area(o.point,400,50+50*n,name,0,0,ICE)
			for u in f.around(o.point,400): slow(f,u,name,3+0.5*n,0.3,20)
		"A04C":
			if f.has(v,"魔免"): return
			var count := 2+n if v.player else 20
			f.disable(v,0.5*count,"缠绕")
			f.disable(v,0.5*count,"缴械")
			dot(f,v,count,0.5,50,name,0,0)
		"A03R":
			f.state.quadrant = 0
			var power: float = [105,170,250,310][n-1+int(f.scepter)]
			channel(f,10,100,0.1,func(g):
				g.state.quadrant = (g.state.quadrant+1)%4
				var angle: float = PI*0.5*(g.state.quadrant+g.random.randf())
				var at: Vector2 = h.pos + Vector2.from_angle(angle)*g.random.randf_range(140,860)
				for u in g.around(h.pos,860):
					slow(g,u,name,1,0.5 if g.scepter else 0.3,100 if g.scepter else 30)
				g.area(at,325,power,name,0,0,ICE)
			)


func pulse(f) -> void:
	if f.code=="Huth" and f.has(f.hero,"激怒"):
		f.hero.buffs["激怒"].mods.dmg = floori(f.hero.hp*(0.04+0.01*f.ranks[3]))


func attack(f,source: Dictionary,v: Dictionary,value: float) -> float:
	if source!=f.hero: return value
	if f.code=="Ewar":
		if v!=f.state.get("focus",{}): source.buffs.erase("幻影突袭")
		if f.ranks[3]: return crit(f,source,value,15,1.2+1.1*f.ranks[3])
	if f.code=="Huth":
		if f.has(source,"超强力量"):
			f.state.left -= 1
			if f.state.left==0: source.buffs.erase("超强力量")
		if f.ranks[2]:
			var stacks := 1+int(f.stat(v,"swipes"))
			f.buff(v,"怒意狂击",15,{"swipes":stacks})
			return value+minf(500,(10+5*f.ranks[2])*stacks)
	return value


func landed(f,source: Dictionary,v: Dictionary,_dealt: float) -> void:
	if source==f.hero and f.code=="Edem" and f.ranks[0] and not f.has(v,"魔免"):
		f.hit(v,0.6*drain(v,16+12*f.ranks[0]),"法力损毁",1)
