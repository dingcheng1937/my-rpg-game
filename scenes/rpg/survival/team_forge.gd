extends RefCounted
## Quote and confirm against the live squad. Rows carry identities, never
## mutable inventory references. Neither looking nor opting in unequips gear.
const Items = preload("res://scenes/hunt/items.gd")


static func _parts(id: int, needed: Dictionary) -> void:
	for part in Items.parts(id):
		if needed.has(part): continue
		needed[part] = true
		_parts(part,needed)


static func quote(b, buyer: int, id: int, selected: Array = []) -> Dictionary:
	if buyer<0 or buyer>=b.party.size() or b.party[buyer].hp<=0 or Items.price(id)<=0: return {}
	var build = b.party[buyer].build
	var needed := {}
	_parts(id,needed)
	var choices := []
	var approved := []
	for h in b.party:
		for slot in h.build.gear.size():
			var piece: Dictionary = h.build._worn[slot]
			if piece.is_empty() or not needed.has(piece.item): continue
			var option := {"owner":h.party_index,"slot":slot,"uid":piece.uid,"item":piece.item,
				"source":"gear","locked":h.hp<=0}
			choices.append(option)
			if not option.locked and piece.uid in selected: approved.append(option)

	var order: Dictionary = build.offer_from(id,approved)
	if order.is_empty(): return {}
	# A complete subrecipe in storage can be worth as much as a worn
	# component. Keep that component on the hero if it saves no gold.
	for i in range(approved.size()-1,-1,-1):
		var remaining := approved.duplicate()
		remaining.remove_at(i)
		var alternative: Dictionary = build.offer_from(id,remaining)
		if alternative.price<=order.price and alternative.restricted.size()<=order.restricted.size():
			approved = remaining
			order = alternative

	order.buyer = buyer
	order.balance = build.gold
	order.options = choices
	order.chosen = []
	# Only a slot on the buyer may be refilled by the finished item.
	order.slots.clear()
	for row in order.rows:
		if row.source=="bag": row.uid = build.bag[row.slot].uid
		elif row.source=="gear":
			order.chosen.append(row.uid)
			if row.owner==buyer: order.slots.append(row.slot)
	order.free = build.free_slot(id) if order.slots.is_empty() else -1
	return order


static func confirm(b, buyer: int, pending: Dictionary, equip: bool) -> bool:
	if buyer<0 or buyer>=b.party.size() or pending.is_empty(): return false
	var build = b.party[buyer].build
	var order := quote(b,buyer,pending.item,pending.chosen)
	if order!=pending:
		return build._fail("队员、材料或余额已变化，请重新核对")
	if not order.restricted.is_empty(): return build._fail("请到神秘商店购买所缺材料")
	if order.price>build.gold: return build._fail("还差 %d 金" % (order.price-build.gold))
	if equip and order.free<0: return build._fail("无法穿到所选空格")
	var slot: int = order.free if equip else -1
	if not order.slots.is_empty(): slot = order.slots.front()

	# All validation precedes the first write. No signals or callbacks until
	# every affected loadout contains its final physical items.
	var changed := {buyer:true}
	var used := []
	order.bag.sort()
	order.bag.reverse()
	for i in order.bag: used.append(build.bag.pop_at(i))
	for row in order.rows:
		if row.source!="gear": continue
		var owner = b.party[row.owner].build
		used.append(owner._worn[row.slot])
		owner._put(row.slot,{})
		changed[row.owner] = true
	build.gold -= order.price
	var item: int = order.item
	b.loot.note_item(item)
	var result: Dictionary = build.crafted_item(item,used)
	if slot<0:
		build.bag.append(result)
		b.loot.recent_uid = result.uid
	else:
		build._put(slot,result)
	for index in changed:
		b.party[index].build._rebuild()
		b.actors[index].refresh_equipment()
	var destination := "已收入共享背包" if slot<0 else "穿到第 %d 格" % (slot+1)
	build.message = "%s  ·  %s%s  ·  %s" % [b.Loot.label(b.party[buyer]),
		"购入" if Items.parts(item).is_empty() else "合成",Items.title(item),destination]
	return true
