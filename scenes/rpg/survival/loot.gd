extends RefCounted
## Loot belongs to the world. An order binds an actor and a source, while a
## draft reserves the exact chest only until the player takes or defers it.
const AUTO := -2
const BAG := -1
const STALL_TIME := 4.0
var opened := {}
var claimed := 0
var recent_uid := -1


static func label(h: Dictionary) -> String:
	return "F%d %s" % [h.party_index+1,h.name.right(2)]


func find(b, id: int) -> Dictionary:
	for chest in b.chests:
		if chest.id==id: return chest
	return {}


func in_reach(a, source: Dictionary) -> bool:
	return not source.is_empty() and a.hero.hp>0 and a.hero.pos.distance_to(source.pos)<=a.supplies.pickup_range(a)


func nearest(b, preferred := -1) -> Dictionary:
	if b.hero.get("temporary",false) or b.hero.hp<=0: return {}
	var a = b.current()
	var nearest_source := {}
	var distance := INF
	for source in b.chests:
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
	a.stop()
	a.halted = false
	a.target_id = -1
	a.delivery = {"id":id,"point":source.pos,"nearby":nearby,"best":INF,"stalled":0.0}


func advance(b, a, dt: float) -> void:
	var order: Dictionary = a.delivery
	a.hero.moving = false
	var source := find(b,order.id)
	if source.is_empty():
		a.end_delivery()
		b.notice.emit(label(a.hero)+" 的拾取目标已失效")
		return
	if a.hero.stun>0 or in_reach(a,source): return
	if order.nearby:
		a.end_delivery()
		b.notice.emit(label(a.hero)+" 已离开拾取范围")
		return
	if a.hero.get("item_root",0.0)>0: return
	# Give obstacle steering time to round a tree, but stop if it loops.
	var d: float = a.hero.pos.distance_to(order.point)
	if d<order.best-1.0:
		order.best = d
		order.stalled = 0.0
	else:
		order.stalled += dt
		if order.stalled>=STALL_TIME:
			a.end_delivery()
			b.notice.emit(label(a.hero)+" 无法到达，已停止拾取")
			return
	a._walk(a.hero,order.point,a.loadout.stats.speed*a.SCALE,dt)


func resolve(b) -> void:
	# Run after deaths, boss rescue and level-up decisions for this tick.
	if b.blocked(): return
	for a in b.actors:
		if a.delivery.is_empty() or a.hero.hp<=0 or a.hero.stun>0: continue
		var source := find(b,a.delivery.id)
		if in_reach(a,source):
			open(b,a,source.id)
			return


func open(b, a, id: int) -> Dictionary:
	if b.blocked(): return {}
	var chest := find(b,id)
	if not in_reach(a,chest): return {}
	if not chest.has("cards"):
		chest.cards = b.Items.choices(chest.tier,b.loot_roll,chest.level)
	opened = {"source":chest,"owner":a.hero.party_index}
	a.end_delivery()
	return chest


func close(b) -> void:
	if opened.is_empty(): return
	var id: int = opened.source.id
	opened = {}
	# Even on Esc, a second approach to this same box must not reopen it.
	for a in b.actors:
		if a.delivery.get("id",-1)==id: a.end_delivery()
	b.command_queue.cancel_pickups(id)


func claim(b, index: int, slot := AUTO) -> Dictionary:
	if opened.is_empty() or b.phase!="fight" or b.rescues>0 or not b.growth.pending.is_empty(): return {}
	var chest: Dictionary = opened.source
	var a = b.actors[opened.owner]
	if not is_same(find(b,chest.id),chest) or not in_reach(a,chest): return {}
	if index<0 or index>=chest.cards.size(): return {}
	var id: int = chest.cards[index]
	var build = a.loadout
	if slot==AUTO: slot = build.free_slot(id)
	if slot<BAG or slot>=build.gear.size(): return {}
	if slot>=0 and b.Items.scroll(id) and not b.Items.active(id): return {}
	var replaced: bool = slot>=0 and build.gear[slot]>=0
	if not build.claim(id,slot,true): return {}
	if slot==BAG or replaced: recent_uid = build.bag.back().uid
	a.supplies.collected(a,chest.pos)
	b.chests.erase(chest)
	claimed += 1
	close(b)
	a.sync_stats()
	a.project_order()
	return {"owner":a.hero.party_index,"item":id,"slot":slot,"replaced":replaced}
