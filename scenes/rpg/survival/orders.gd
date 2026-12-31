extends "res://scenes/rpg/tactics/command_queue.gd"
## Store physical item identity as well as slot. Swapping two identical
## items while paused must not silently spend the other item's charges.
signal accepted(unit: Dictionary, action: String, point: Vector2, target: int)


func _in_progress(h: Dictionary) -> bool:
	# Guard and alert have no destination. Their current swing still owns
	# the unit until release, without turning a stationary shot into pursuit.
	return super(h) or h.windup >= 0


func issue(b, h: Dictionary, order: Dictionary, append: bool, frozen: bool) -> bool:
	if b.blocked(): return false
	if h.get("temporary",false) and order.action not in b.Companions.ACTIONS: return false
	var saved := order.duplicate()
	if saved.action.begins_with("item_"):
		var slot := int(saved.action.get_slice("_",1))
		if slot < 0 or slot >= 6 or h.build.gear[slot]<0: return false
		saved.piece = h.build._worn[slot].uid
		saved.item = h.build.gear[slot]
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
	if order.has("skill"):
		var slot := 0 if order.action == "cast" else int(order.action.get_slice("_",1))
		if h.build.slots[slot] != order.skill: return false
	if not super(b,h,order): return false
	if order.get("formation",false): h.formation_goal = h.goal
	return true
