extends RefCounted
## Loot belongs to the world. An order binds an actor and a source, while a
## draft reserves the exact chest only until the player takes or defers it.
signal received(result: Dictionary)
signal feedback(message: String)
const AUTO := -2
const BAG := -1
const STALL_TIME := 4.0
var opened := {}
var acquired := {}
var claimed := 0
var recent_uid := -1
var ground: Array[Dictionary] = []
# Positive IDs belong to camps. Each landing has its own ID so an old
# pickup order can never follow a piece dropped again somewhere else.
var _next_drop := -2


static func short_name(h: Dictionary) -> String:
	return "火枪" if h.get("hero_id","")=="Usyl" else h.name.right(2)


static func label(h: Dictionary) -> String:
	return "F%d %s" % [h.party_index+1,short_name(h)]


func find(b, id: int) -> Dictionary:
	for source in (ground if id<0 else b.chests):
		if source.id==id: return source
	return {}


func sources(b) -> Array:
	return b.chests if ground.is_empty() else b.chests+ground


func tick_ground(dt: float) -> void:
	for drop in ground:
		drop.piece.cd = maxf(0.0,drop.piece.cd-dt)


func in_reach(a, source: Dictionary) -> bool:
	if source.is_empty() or a.hero.hp<=0: return false
	var distance: float = a.hero.pos.distance_to(source.pos)
	return distance<=(a.CHEST_RANGE if source.has("piece") else a.supplies.pickup_range(a))


func nearest(b, preferred := -1, include_ground := true) -> Dictionary:
	if b.hero.get("temporary",false) or b.hero.hp<=0: return {}
	var a = b.current()
	var nearest_source := {}
	var distance := INF
	for source in (sources(b) if include_ground else b.chests):
		if not in_reach(a,source) or not b.visible_at(source.pos): continue
		if source.id==preferred: return source
		var d: float = a.hero.pos.distance_squared_to(source.pos)
		if d<distance:
			distance = d
			nearest_source = source
	return nearest_source


func can_pick(b, a, id: int, nearby: bool) -> bool:
	var source := find(b,id)
	return not source.is_empty() and b.visible_at(source.pos) and (not nearby or in_reach(a,source))


func start(b, a, id: int, nearby: bool) -> void:
	var source := find(b,id)
	_start(a,{"id":id,"point":source.pos,"nearby":nearby})


func _start(a, order: Dictionary) -> void:
	a.stop()
	a.halted = false
	a.target_id = -1
	order.best = INF
	order.stalled = 0.0
	a.delivery = order


func is_transfer(action: String) -> bool:
	return action.begins_with("give_") or action.begins_with("drop_")


func transfer_error(b, h: Dictionary, action: String, point: Vector2, target: int, uid := -1) -> String:
	var slot := int(action.get_slice("_",1))
	if h.hp<=0 or h.get("temporary",false) or slot<0 or slot>=6: return "无法交付"
	var piece: Dictionary = h.build._worn[slot]
	if piece.is_empty() or (uid!=-1 and piece.uid!=uid): return "原物已移动，指令取消"
	if action.begins_with("drop_"):
		if not point.is_finite() or not b._outside(point,h.pos).is_equal_approx(point):
			return "此处无法放下物品"
		return ""
	if target<0 or target>=b.party.size() or h.party_index==target: return "请选择其他英雄"
	var ally: Dictionary = b.party[target]
	if ally.hp<=0: return label(ally)+" 已倒地，未交付"
	if ally.build.free_slot(piece.item)<0: return label(ally)+" 六格已满，未交付"
	return ""


func start_transfer(a, action: String, point: Vector2, target: int) -> void:
	var slot := int(action.get_slice("_",1))
	_start(a,{"action":action,"slot":slot,"uid":a.loadout._worn[slot].uid,
		"point":point,"to":target if action.begins_with("give_") else -1})


func _ready_to_transfer(b, a, order: Dictionary) -> bool:
	var reason := transfer_error(b,a.hero,order.action,order.point,order.to,order.uid)
	if not reason.is_empty():
		a.end_delivery()
		feedback.emit(reason)
		return false
	if order.to>=0: order.point = b.party[order.to].pos
	return a.hero.pos.distance_to(order.point)<=a.CHEST_RANGE


func advance(b, a, dt: float) -> void:
	var order: Dictionary = a.delivery
	a.hero.moving = false
	if order.has("uid"):
		if _ready_to_transfer(b,a,order) or a.delivery.is_empty(): return
	else:
		var source := find(b,order.id)
		if source.is_empty():
			a.end_delivery()
			feedback.emit(label(a.hero)+" 的拾取目标已失效")
			return
		if in_reach(a,source): return
		if order.nearby:
			a.end_delivery()
			feedback.emit(label(a.hero)+" 已离开拾取范围")
			return
	if a.hero.stun>0 or a.hero.get("item_root",0.0)>0: return
	# Give obstacle steering time to round a tree, but stop if it loops.
	var d: float = a.hero.pos.distance_to(order.point)
	if d<order.best-1.0:
		order.best = d
		order.stalled = 0.0
	else:
		order.stalled += dt
		if order.stalled>=STALL_TIME:
			a.end_delivery()
			feedback.emit(label(a.hero)+" 无法到达，已停止")
			return
	a._walk(a.hero,order.point,a.loadout.stats.speed*a.SCALE,dt)


func resolve(b) -> void:
	# Run after deaths, boss rescue and level-up decisions for this tick.
	if b.blocked(): return
	for a in b.actors:
		if a.delivery.is_empty() or a.hero.hp<=0 or a.hero.stun>0: continue
		if a.delivery.has("uid"):
			if _ready_to_transfer(b,a,a.delivery): _transfer(b,a)
			continue
		var source := find(b,a.delivery.id)
		if in_reach(a,source):
			if source.has("piece"):
				recover(b,a,source)
				continue
			open(b,a,source.id)
			return


func open(b, a, id: int) -> Dictionary:
	if b.blocked() or id<0: return {}
	var chest := find(b,id)
	if not in_reach(a,chest): return {}
	if not chest.has("cards"):
		var obtained: Array = acquired.keys()
		for other in b.chests:
			if other.has("cards"): obtained.append_array(other.cards)
		chest.cards = b.Items.choices(chest.tier,b.loot_roll,chest.level,obtained,b.rogue)
	opened = {"source":chest,"owner":a.hero.party_index}
	a.end_delivery(true)
	return chest


func close(b) -> void:
	if opened.is_empty(): return
	var id: int = opened.source.id
	opened = {}
	_cancel_pickups(b,id)


func note_item(id: int) -> void:
	acquired[id] = true


func _cancel_pickups(b, id: int) -> void:
	# Even on Esc, a second approach to this same box must not reopen it.
	for a in b.actors:
		if a.delivery.get("id",-1)==id: a.end_delivery()
	b.command_queue.cancel_pickups(id)


func claim(b, index: int, slot := AUTO, recipient := -1) -> Dictionary:
	if opened.is_empty() or b.phase!="fight" or b.rescues>0 or not b.growth.pending.is_empty(): return {}
	var chest: Dictionary = opened.source
	var opener = b.actors[opened.owner]
	if not is_same(find(b,chest.id),chest) or not in_reach(opener,chest): return {}
	# Only the opener made the trip. Choosing another wearer does not borrow
	# that hero's courier, change the active hero or roll this chest again.
	if recipient==-1: recipient = opened.owner
	if recipient<0 or recipient>=b.party.size() or b.party[recipient].hp<=0: return {}
	if index<0 or index>=chest.cards.size(): return {}
	var id: int = chest.cards[index]
	var build = b.actors[recipient].loadout
	if slot==AUTO: slot = build.free_slot(id)
	if slot<BAG or slot>=build.gear.size(): return {}
	if slot>=0 and build.material_only(id): return {}
	var replaced: bool = slot>=0 and build.gear[slot]>=0
	if not build.claim(id,slot,true): return {}
	note_item(id)
	if slot==BAG or replaced: recent_uid = build.bag.back().uid
	opener.supplies.collected(opener,chest.pos)
	b.chests.erase(chest)
	claimed += 1
	close(b)
	b.actors[recipient].refresh_equipment()
	var result := {"owner":recipient,"item":id,"slot":slot,"replaced":replaced}
	received.emit(result)
	return result


func recover(b, a, source: Dictionary) -> bool:
	if b.blocked() or not source.has("piece") or not in_reach(a,source): return false
	if not is_same(find(b,source.id),source): return false
	var piece: Dictionary = source.piece
	var slot: int = a.loadout.free_slot(piece.item)
	if not a.loadout.receive(piece,slot): return false
	note_item(piece.item)
	# Direct F can replace a different active pickup. End it only after
	# the new receipt succeeds, keeping explicit Shift follow-ups queued.
	a.end_delivery(true)
	if slot==BAG: recent_uid = piece.uid
	ground.erase(source)
	_cancel_pickups(b,source.id)
	a.refresh_equipment()
	received.emit({"owner":a.hero.party_index,"item":piece.item,"slot":slot,"replaced":false})
	return true


func _transfer(b, a) -> void:
	var order: Dictionary = a.delivery
	var piece: Dictionary = a.loadout._worn[order.slot]
	var slot := -1
	if order.to>=0:
		var build = b.party[order.to].build
		slot = build.free_slot(piece.item)
		if slot<0 or not build.receive(piece,slot):
			a.end_delivery(true)
			return
	else:
		ground.append({"id":_next_drop,"pos":order.point,"piece":piece,"tier":b.Items.tier(piece.item)})
		_next_drop -= 1
	a.loadout.consume(order.slot)
	a.end_delivery()
	a.refresh_equipment()
	if order.to>=0:
		b.actors[order.to].refresh_equipment()
		received.emit({"owner":order.to,"item":piece.item,"slot":slot,"replaced":false})
	else:
		feedback.emit("%s 放下了%s    ·    右键捡回" % [label(a.hero),b.Items.title(piece.item)])
