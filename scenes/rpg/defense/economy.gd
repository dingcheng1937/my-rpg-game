extends RefCounted

const Core = preload("res://combat/core.gd")
## One purse per defense. Builds still own the actual components, equipment
## instances and their cooldowns, even when the player selects another hero.
const Items = preload("res://scenes/hunt/items.gd")
const FORCE := 169
const MEK := 107
const PURGE := 98
const CYCLONE := 104
const IDS := [FORCE, MEK, PURGE, CYCLONE]
const MAIL := 42
const REST_PRICE := 400
const HEAL_RADIUS := 260.0
const LIFT_DURATION := 2.5
const PURGE_DURATION := 4.0

var gold := 1200
var mail_owner := -1
var rests := 0
var revives := 0
var acquired: Array[Dictionary] = []


func _recipient_blocker(b, index: int) -> String:
	if b.phase != "fight" or b.boss_dead: return "战斗已结束"
	if index < 0 or index >= b.party.size(): return "请选择队员"
	if b.party[index].hp <= 0: return "阵亡队员无法领取"
	return ""


func mail_blocker(b, index: int) -> String:
	if not b.near_cleared: return "尚未清除近营"
	if mail_owner >= 0: return "锁子甲已领取"
	return _recipient_blocker(b,index)


func claim_mail(b, index: int) -> bool:
	if not mail_blocker(b,index).is_empty(): return false
	var h: Dictionary = b.party[index]
	var slot: int = h.build.free_slot(MAIL)
	if slot < 2 or not h.build.claim(MAIL,slot,true): return false
	mail_owner = index
	b.cue.emit("pickup",h.pos,h.pos,0.0)
	b.notice.emit("%s 已装备锁子甲" % h.name)
	return true


func price(b, index: int, id: int) -> int:
	if id not in IDS or index < 0 or index >= b.party.size(): return -1
	return b.party[index].build.offer(id,true).price


func _free_slot(h: Dictionary) -> int:
	for slot in 2:
		if h.build.gear[slot] == -1: return slot
	return -1


func buy_blocker(b, index: int, id: int) -> String:
	var error := _recipient_blocker(b,index)
	if not error.is_empty(): return error
	if id not in IDS: return "本关不可合成此装备"
	for entry in acquired:
		if entry.id == id: return "全队限购一件"
	if _free_slot(b.party[index]) < 0: return "该队员的主动格已满"
	var cost := price(b,index,id)
	if gold < cost: return "还差 %d 金" % (cost-gold)
	return ""


## Called on confirmation only. Forge reserves each component once. If the
## result replaces worn mail, move that same instance to the X or C slot.
func buy(b, index: int, id: int) -> bool:
	if not buy_blocker(b,index,id).is_empty(): return false
	var h: Dictionary = b.party[index]
	var run = h.build
	var slot := _free_slot(h)
	var previous: int = run.gold
	run.gold = gold
	var ok: bool = run.forge(id,true,true)
	var cost: int = gold-run.gold
	run.gold = previous
	if not ok: return false
	var worn: int = run.gear.find(id)
	if worn >= 0: run.unequip(worn)
	run.equip(run.bag.size()-1,slot)
	# Preserve the recipient's health and mana fractions, like Hunt.sync_stats.
	h.hp = run.stats.max_hp*(h.hp/h.max_hp)
	h.mp = run.stats.max_mp*(h.mp/h.max_mp)
	h.max_hp = run.stats.max_hp
	h.max_mp = run.stats.max_mp
	gold -= cost
	acquired.append({"id":id,"owner":index,"at":b.clock,"price":cost,"uses":0})
	b.cue.emit("pickup",h.pos,h.pos,0.0)
	b.notice.emit("%s 已装备%s  ·  −%d 金" % [h.name,Items.title(id),cost])
	return true


func _at_fire(b, h: Dictionary) -> bool:
	return h.hp > 0 and h.pos.distance_to(b.fire_pos) <= b.FIRE_RADIUS


func rest_blocker(b, index: int) -> String:
	if b.phase != "fight" or b.boss_dead: return "战斗已结束"
	if index < 0 or index >= b.party.size(): return "请选择队员"
	if not b.fire_safe(): return "篝火附近仍有威胁"
	var h: Dictionary = b.party[index]
	if h.hp > 0:
		if not _at_fire(b,h): return "该队员未到篝火旁"
		if h.hp >= h.max_hp and h.mp >= h.max_mp and h.potions >= 2: return "无需补给"
	elif not b.party.any(func(ally): return _at_fire(b,ally)):
		return "需要存活队员到场复活"
	if gold < REST_PRICE: return "还差 %d 金" % (REST_PRICE-gold)
	return ""


func rest(b, index: int) -> bool:
	if not rest_blocker(b,index).is_empty(): return false
	var h: Dictionary = b.party[index]
	var fallen: bool = h.hp <= 0
	if fallen:
		b.revive_member(h)
		revives += 1
	else:
		h.hp = h.max_hp
		h.mp = h.max_mp
		h.potions = 2
	gold -= REST_PRICE
	rests += 1
	b.cue.emit("heal",h.pos,h.pos,0.0)
	b.notice.emit("%s 已%s  ·  −%d 金" % [h.name,"复活" if fallen else "补满",REST_PRICE])
	return true


func item_id(h: Dictionary, slot: int) -> int:
	if slot < 0 or slot > 1: return -1
	var id: int = h.build.gear[slot]
	return id if id in IDS else -1


func _in_heal_range(h: Dictionary, ally: Dictionary) -> bool:
	return ally.hp > 0 and ally.hp < ally.max_hp and h.pos.distance_to(ally.pos) <= HEAL_RADIUS


func use_blocker(b, h: Dictionary, slot: int, point: Vector2, target: int) -> String:
	var id := item_id(h,slot)
	if id < 0: return "主动装备格为空"
	if b.phase != "fight" or b.boss_dead or h.hp <= 0 or h.stun > 0: return "当前无法使用装备"
	var piece: Dictionary = h.build._worn[slot]
	if piece.cd > b.EPS: return "装备冷却中"
	if h.mp < Items.cost(id): return "法力不足"
	if id == MEK:
		if not b.party.any(func(ally): return _in_heal_range(h,ally)): return "范围内无人受伤"
		return ""
	if id == PURGE and piece.charges <= 0: return "驱散次数已用尽"
	if id == FORCE and target < 0:
		if not point.is_finite() or h.pos.is_equal_approx(point): return "请选择推动方向"
	else:
		var u: Dictionary = b.enemy(target)
		if u.is_empty() or u.hp <= 0 or not b.visible_at(u.pos) or u.get("item_invulnerable",false):
			return "请选择可攻击的敌人"
		if b.is_boss_unit(u) and (h.pos.distance_to(b.boss_pos) > b.BOSS_RADIUS or b._by_squad[u.squad_id].state == "return"):
			return "请在赤旗范围内交战"
		if id == PURGE and u.get("ward",0.0) <= 0: return "目标没有可驱散的护甲"
		point = u.pos
	if h.pos.distance_to(point) > Items.reach(id): return "超出装备施放距离"
	return ""


func can_use(b, h: Dictionary, slot: int, point: Vector2, target: int) -> bool:
	return use_blocker(b,h,slot,point,target).is_empty()


func use(b, h: Dictionary, slot: int, point: Vector2, target: int) -> bool:
	if not can_use(b,h,slot,point,target): return false
	var piece: Dictionary = h.build._worn[slot]
	var id: int = piece.item
	Core.spend(h, Items.cost(id))
	h.mana_spent += int(Items.cost(id))
	h.recover_at = b.clock+b.MANA_DELAY
	piece.cd = Items.cooldown(id)
	for entry in acquired:
		if entry.id == id: entry.uses += 1
	var u: Dictionary = b.enemy(target) if id != MEK else {}
	if not u.is_empty():
		if b.is_boss_unit(u): b._guard_flag()
		else: b._engage(b._by_squad[u.squad_id])
	match id:
		FORCE:
			var unit := h if u.is_empty() else u
			var direction: Vector2 = h.pos.direction_to(point if u.is_empty() else u.pos)
			if direction.is_zero_approx(): direction = h.dir
			var end: Vector2 = b._outside(unit.pos+direction*600.0*b.SCALE,unit.pos)
			if u.is_empty():
				b._idle(h)
				h.guarding = false
			elif b.is_boss_unit(u):
				end = b.boss_pos + (end-b.boss_pos).limit_length(b.BOSS_RADIUS)
			b.cue.emit("move",unit.pos,end,0.0)
			unit.pos = end
		MEK:
			for ally in b.party:
				if not _in_heal_range(h,ally): continue
				var amount := minf(250.0,ally.max_hp-ally.hp)
				Core.restore(ally, amount)
				b.cue.emit("heal",ally.pos,ally.pos,amount)
		PURGE:
			piece.charges -= 1
			u.ward = 0.0
			u.purge_left = PURGE_DURATION
			u.item_speed = 0.1
			b.notice.emit("%s 的护甲已驱散" % u.name)
			b.cue.emit("buff",u.pos,u.pos,0.0)
		CYCLONE:
			b.stun_enemy(u,LIFT_DURATION)
			u.item_invulnerable = true
			u.cyclone_left = LIFT_DURATION
			u.cyclone_owner = h.party_index
			b.cue.emit("buff",u.pos,u.pos,0.0)
	return true


func tick(b, dt: float) -> void:
	if dt <= 0: return
	for h in b.party: h.build.tick(dt)
	for u in b.enemies:
		if u.get("purge_left",0.0) > 0:
			u.purge_left = maxf(0.0,u.purge_left-dt)
			if b._by_squad[u.squad_id].state == "return": u.purge_left = 0.0
			u.item_speed = maxf(0.1,1.0-u.purge_left/PURGE_DURATION)
		if u.get("cyclone_left",0.0) <= 0: continue
		u.cyclone_left = maxf(0.0,u.cyclone_left-dt)
		if u.cyclone_left > b.EPS: continue
		u.cyclone_left = 0.0
		u.item_invulnerable = false
		b.strike(b.party[u.cyclone_owner],u,50.0,"magic")
