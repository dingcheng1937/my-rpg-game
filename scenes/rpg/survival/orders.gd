extends "res://scenes/rpg/tactics/command_queue.gd"
## Store physical item identity as well as slot. Swapping two identical
## items while paused must not silently spend the other item's charges.
signal accepted(unit: Dictionary, action: String, point: Vector2, target: int)


func cancel_pickups(id: int) -> void:
	for i in _pending.keys():
		var plans: Array = _pending[i]
		for j in range(plans.size()-1,-1,-1):
			if plans[j].action in ["pickup","collect"] and plans[j].target==id:
				if j==0: _replace.erase(i)
				plans.remove_at(j)
		if plans.is_empty(): clear(i)


func _in_progress(h: Dictionary) -> bool:
	# Guard and alert have no destination. Their current swing still owns
	# the unit until release, without turning a stationary shot into pursuit.
	return super(h) or h.windup >= 0


func issue(b, h: Dictionary, order: Dictionary, append: bool, frozen: bool) -> bool:
	if b.blocked(): return false
	if h.get("temporary",false) and order.action not in b.Companions.ACTIONS: return false
	var saved := order.duplicate()
	if saved.action.begins_with("item_") or b.loot.is_transfer(saved.action) or saved.action.begins_with("swap_"):
		var slot := int(saved.action.get_slice("_",1))
		if slot < 0 or slot >= 6 or h.build.gear[slot]<0: return false
		saved.piece = h.build._worn[slot].uid
		saved.item = h.build.gear[slot]
	if saved.action.begins_with("item_"):
		if not b.actors[h.party_index].item_aim_error(saved.item,saved.point,saved.target).is_empty(): return false
		# Retain the recipient through movement. A ground target must stay a
		# location even if the enemy under the pointer dies before execution.
		if saved.target<=0 and b.Items.Effects.aimed_at_self(saved.item,h.pos,saved.point):
			saved.on_self = true
		elif b.Items.target(saved.item)!="enemy" and saved.item!=169:
			saved.target = -1
	elif saved.action.begins_with("swap_"):
		if saved.target<0 or saved.target>=6: return false
		saved.other = h.build._worn[saved.target].get("uid",-1)
	elif b.loot.is_transfer(saved.action):
		var reason: String = b.loot.transfer_error(b,h,saved.action,saved.point,saved.target)
		if not reason.is_empty():
			b.notice.emit(reason)
			return false
	elif saved.action == "cast" or saved.action.begins_with("skill_"):
		var slot := 0 if saved.action=="cast" else int(saved.action.get_slice("_",1))
		if slot<0 or slot>=4 or h.build.slots[slot]<0: return false
		saved.skill = h.build.slots[slot]
	if not super(b,h,saved,append,frozen): return false
	accepted.emit(h,saved.action,saved.point,saved.target)
	return true


func _run(b, h: Dictionary, order: Dictionary) -> bool:
	if order.has("piece"):
		var slot := int(order.action.get_slice("_",1))
		if h.build.gear[slot] != order.item or h.build._worn[slot].get("uid",-1)!=order.piece: return false
		if order.has("other") and h.build._worn[order.target].get("uid",-1)!=order.other: return false
		if order.get("on_self",false): order.point = h.pos
	if order.has("skill"):
		var slot := 0 if order.action == "cast" else int(order.action.get_slice("_",1))
		if h.build.slots[slot] != order.skill: return false
	if not super(b,h,order): return false
	if order.get("formation",false): h.formation_goal = h.goal
	return true
