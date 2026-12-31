extends RefCounted

const Core = preload("res://combat/core.gd")

# Target type, mana, cooldown, cast range in field pixels, and in-game description.
const USE := {
	187:["self",0,0,0,"启用动物信使，每 12 秒可代取 250 范围内的宝箱"],
	188:["self",0,0,0,"将已启用的动物信使升级为飞行信使"],
	189:["self",0,0,0,"启用飞行信使，每 6 秒可代取 480 范围内的宝箱"],
	192:["point",0,12,350.4,"闪烁至指定位置，受到伤害后 3 秒内禁用"],
	193:["self",0,5,0,"普攻对普通小队增伤，近战 32%、远程 12%。主动砍倒附近一棵树"],
	195:["self",75,65,0,"引导 3 秒后返回起点，移动或受伤打断"],
	196:["self",0,0,0,"吃掉附近的树，在 16 秒内恢复 115 生命，共 4 次"],
	197:["self",0,0,0,"10 秒恢复 400 生命，受伤中断"],
	198:["self",0,0,0,"40 秒恢复 150 法力，受伤中断"],
	199:["self",0,1,0,"3 秒恢复 135 生命和 70 法力，受伤中断。靠近出生点补满 3 次"],
	200:["point",0,1,160,"放置侦查守卫，7 分钟内标记附近小队等级，共 2 次"],
	201:["point",0,1,160,"放置岗哨守卫，4 分钟内识破狙击手的伪装，共 2 次"],
	202:["self",0,60,0,"揭示周围伪装单位 12 秒并降低其移速 15%，共 2 次"],
	203:["self",0,90,0,"隐匿并加速 15%，持续 35 秒，靠近队长或攻击时解除"],
	204:["self",0,0,0,"瞬间恢复 2500 生命与 1000 法力"],
}
var channel := 0.0
var tp_ready := 0.0
var origin := Vector2.ZERO
var smoke_until := 0.0
var recovery := {}
var wards: Array[Dictionary] = []
var courier := 0
var delivery := 0.0


func pickup_range(b) -> float:
	if b.clock >= delivery and courier > 0: return 480.0 if courier == 2 else 250.0
	return b.CHEST_RANGE


func collected(b, point: Vector2) -> void:
	if b.hero.pos.distance_to(point) > b.CHEST_RANGE:
		delivery = b.clock + (6.0 if courier == 2 else 12.0)


func smoked(b) -> bool:
	return b.clock < smoke_until


func revealed(b,u: Dictionary) -> bool:
	if u.get("reveal",0.0)>b.clock: return true
	if 194 in b.loadout.gear and b.hero.pos.distance_to(u.pos)<=335: return true
	for ward in wards:
		if ward.item==201 and ward.pos.distance_to(u.pos)<=260: return true
	return false


func camouflaged(b,u: Dictionary) -> bool:
	return u.kind=="sniper" and not u.captain and b.hero.pos.distance_to(u.pos)>110 and not revealed(b,u)


func _near_tree(b) -> int:
	var best := -1
	var distance := 165.0
	for i in b.obstacles.size():
		var obstacle: Dictionary = b.obstacles[i]
		if obstacle.kind!="tree": continue
		var d: float = b.hero.pos.distance_to(obstacle.pos)
		if d < distance:
			distance = d
			best = i
	return best


func _heal(b,hp: float,mp: float) -> void:
	var h: Dictionary = b.hero
	Core.restore(h, hp)
	Core.restore(h, mp, true)


func use(b,slot: int,point: Vector2,_id: int) -> bool:
	var l = b.loadout
	var h: Dictionary = b.hero
	var piece: Dictionary = l._worn[slot]
	var item: int = piece.item
	if item not in USE: return b._reject("被动物品，无需主动使用")
	var spec: Array = USE[item]
	var remaining := maxf(piece.cd,b.item_effects.remaining(b,item))
	if remaining > 0.0001: return b._reject("冷却还剩 %.1f 秒" % remaining)
	if spec[1] > h.mp: return b._reject("法力不足")
	if spec[0]=="point":
		if not point.is_finite(): return b._reject("请选择目标地点")
		if h.pos.distance_to(point)>spec[3]: return b._reject("超出施放范围")
	if item in [187,189] and courier >= (1 if item==187 else 2): return b._reject("信使已启用")
	if item==188 and courier!=1: return b._reject("需要先启用动物信使")
	if item in [193,196] and _near_tree(b)<0: return b._reject("请靠近一棵树")
	if item==199 and piece.charges<=0: return b._reject("空瓶，返回出生点补充")
	if item==197 and h.hp>=h.max_hp: return b._reject("生命已满")
	if item==198 and h.mp>=h.max_mp: return b._reject("法力已满")
	if item in [199,204] and h.hp>=h.max_hp and h.mp>=h.max_mp: return b._reject("生命与法力已满")
	if item in recovery: return b._reject("同一补给正在生效")
	if item == 195 and channel > 0: return b._reject("正在引导回城")
	if item == 195 and (b.clock < tp_ready or b.item_effects.travel_cd(b)>0):
		return b._reject("传送物品冷却中")
	Core.spend(h, spec[1])
	b.item_effects.spent_mana(float(spec[1]))
	piece.cd = float(spec[2])
	b.item_effects.share_cooldown(b,item,piece.cd)
	match item:
		187,188,189:
			courier = 1 if item==187 else 2
			delivery = b.clock
			b.notice.emit("动物信使已出发" if courier==1 else "飞行信使已出发")
		192:
			b.stop()
			b.cue.emit("buff",h.pos,h.pos,0)
			h.pos = b._outside(point,h.pos)
		193,196:
			var felled: Dictionary = b.obstacles.pop_at(_near_tree(b))
			b.cue.emit("fell",felled.pos,felled.pos,0)
			if item==196: recovery[item] = [16.0,115.0/16,0]
		195:
			b.stop()
			origin = h.pos
			channel = b.clock+3.0
			tp_ready = b.clock+spec[2]
		197: recovery[item] = [10.0,40,0]
		198: recovery[item] = [40.0,0,3.75]
		199: recovery[item] = [3.0,45,70.0/3]
		200,201:
			wards.append({"item":item,"pos":point,"until":b.clock+(420 if item==200 else 240)})
		202:
			for u: Dictionary in b.enemies:
				if u.hp<=0 or h.pos.distance_to(u.pos)>306: continue
				if camouflaged(b,u): b.item_effects._tag(b,u,"dust",12.0)
				u.reveal = b.clock + 12.0
		203:
			smoke_until = b.clock + 35.0
			l.supply_bonus.speed_pct = 0.15
			l._rebuild()
		204: _heal(b,2500,1000)
	if item in [196,199,200,201,202]:
		piece.charges -= 1
		if piece.charges == 0 and item!=199: l.consume(slot)
	elif item not in [192,193]: l.consume(slot)
	b.sync_stats()
	b.cue.emit("buff",h.pos,h.pos,0)
	return true


func _break_smoke(b) -> void:
	if smoke_until <= 0: return
	smoke_until = 0.0
	b.loadout.supply_bonus.erase("speed_pct")
	b.loadout._rebuild()


func tick(b,dt: float) -> void:
	var h: Dictionary = b.hero
	if smoke_until > 0:
		if b.clock>=smoke_until or h.windup>=0 or h.cast!="": _break_smoke(b)
		else:
			for squad in b.squads:
				if squad.captain_id>0 and squad.pos.distance_to(h.pos)<120:
					_break_smoke(b)
					break
	if channel>0:
		if b.moving or h.stun>0 or h.cast!="" or origin.distance_to(h.pos)>1:
			channel = 0.0
			b.notice.emit("回城已中断")
		elif b.clock>=channel:
			b.stop()
			h.pos = b.spawn_point
			channel = 0.0
			b.cue.emit("buff",h.pos,h.pos,0)
	for i in range(wards.size()-1,-1,-1):
		if wards[i].until<=b.clock: wards.remove_at(i)
	for id in recovery.keys():
		var effect: Array = recovery[id]
		var t := minf(dt,effect[0])
		_heal(b,t*effect[1],t*effect[2])
		effect[0] -= t
		if effect[0]<=0: recovery.erase(id)
	if h.pos.distance_to(b.spawn_point)<78 and b.clock>=b._danger_until and 199 not in recovery:
		for piece in b.loadout._worn:
			if piece.get("item",-1)==199: piece.charges = 3


func incoming(b,amount: float,_source: String,_spell: bool) -> float:
	if amount<=0: return amount
	_break_smoke(b)
	if channel>0: b.notice.emit("回城已被打断")
	channel = 0.0
	for item in [197,198,199]: recovery.erase(item)
	if b.item_effects.remaining(b,192)<3: b.item_effects.share_cooldown(b,192,3.0)
	for pieces in [b.loadout._worn,b.loadout.bag]:
		for piece in pieces:
			if piece.get("item",-1)==192: piece.cd = maxf(piece.cd,3.0)
	return amount


func revive(b) -> void:
	var slot: int = b.loadout.gear.find(205)
	if slot < 0: return
	b.loadout.consume(slot)
	b.stop()
	b.hero.hp = b.hero.max_hp
	b.hero.mp = b.hero.max_mp
	b.hero.stun = 0.0
	b.cue.emit("level",b.hero.pos,b.hero.pos,b.loadout.level)
	b.notice.emit("不朽之守护已消耗  ·  原地复活")


func attack_factor(b,u: Dictionary) -> float:
	_break_smoke(b)
	if camouflaged(b,u) and 133 not in b.loadout.gear and b._rng.randf()<0.25:
		b.cue.emit("block",u.pos,u.pos,0)
		return 0.0
	if 193 in b.loadout.gear and not u.boss:
		return 1.32 if b.loadout.melee else 1.12
	return 1.0


func status(b) -> String:
	var labels := PackedStringArray()
	if channel>0: labels.append("回城 %.1f" % maxf(0,channel-b.clock))
	if smoked(b): labels.append("雾隐 %d" % ceili(smoke_until-b.clock))
	if not recovery.is_empty(): labels.append("恢复中")
	if courier>0:
		labels.append("信使 %ds" % ceili(delivery-b.clock) if delivery>b.clock else ("飞行信使" if courier==2 else "动物信使"))
	return "  ".join(labels)
