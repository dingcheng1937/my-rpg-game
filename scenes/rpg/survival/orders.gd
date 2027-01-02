extends "res://scenes/rpg/tactics/command_queue.gd"
## Store physical item identity as well as slot. Swapping two identical
## items while paused must not silently spend the other item's charges.
## Tactical pause enhancements:
## - Independent potion slot (never overwrites main move/attack/cast plan;
##   toggles preview while paused and executes on the first unpaused tick)
## - Cumulative mana & duplicate-cast/ammo pre-check when queueing
## - Pre-queueing orders for stunned heroes while paused (runs on unstun)
signal accepted(unit: Dictionary, action: String, point: Vector2, target: int)

const R = preload("res://scenes/rpg/survival/rogue_book.gd")
var _potions := {} # party_index -> "potion" | "mana"


func clear(index: int) -> void:
	super(index)


func queued_potion(index: int) -> String:
	return _potions.get(index, "")


func planned_mana(b, index: int) -> int:
	var total := 0
	var h: Dictionary = b.unit_at(index)
	if h.is_empty() or h.get("temporary", false):
		return 0
	var a = b.actors[index]
	for order in plans_for(index):
		if order.action == "cast" or order.action.begins_with("skill_"):
			var slot := 0 if order.action == "cast" else int(order.action.get_slice("_", 1))
			total += a.cost(slot)
		elif order.action.begins_with("item_"):
			var slot := int(order.action.get_slice("_", 1))
			var item_id: int = h.build.gear[slot]
			if item_id >= 0:
				total += b.Items.cost(item_id)
	return total


func planned_skill_count(index: int, slot: int) -> int:
	var count := 0
	for order in plans_for(index):
		if (slot == 0 and order.action == "cast") or order.action == "skill_%d" % slot:
			count += 1
	return count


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
	var idx: int = h.party_index
	var act: String = order.action

	# Independent potion handling during pause: never wipes out planned move/cast!
	if act in ["potion", "mana"]:
		if h.get("temporary", false) or h.hp <= 0: return false
		var a = b.actors[idx]
		var p_idx := 0 if act == "potion" else 1
		var label := "生命" if p_idx == 0 else "法力"
		if a.loadout.potions[p_idx] <= 0:
			b.notice.emit("药剂已用完  ·  回篝火按 J 休整，或在背包分解装备")
			return false
		if a.potion_cd > b.EPS:
			b.notice.emit("药剂冷却还剩 %.1f 秒" % a.potion_cd)
			return false
		var cur_v: float = h.hp if p_idx == 0 else h.mp
		var max_v: float = h.max_hp if p_idx == 0 else h.max_mp
		if cur_v >= max_v - b.EPS:
			b.notice.emit(label + "已满")
			return false
		if frozen:
			if _potions.get(idx, "") == act:
				_potions.erase(idx)
				b.notice.emit("已取消 %s 的待饮%s药剂" % [h.name, label])
				return true
			_potions[idx] = act
			var note := "（眩晕结束后饮用）" if h.stun > 0 else "（解停首帧生效，不覆盖主指令）"
			b.notice.emit("%s 已预约%s药剂%s" % [h.name, label, note])
			accepted.emit(h, act, h.pos, -1)
			return true
		if h.stun > 0:
			b.notice.emit("眩晕中，无法使用药剂")
			return false
		if not a.use_potion(p_idx): return false
		h.potions_used += 1
		a.project_order()
		accepted.emit(h, act, h.pos, -1)
		return true

	# Cumulative mana & duplicate-cast/ammo pre-check when queueing
	if (frozen or append) and not h.get("temporary", false):
		var a = b.actors[idx]
		var already_mana := planned_mana(b, idx) if append else 0
		if act == "cast" or act.begins_with("skill_"):
			var slot := 0 if act == "cast" else int(act.get_slice("_", 1))
			if slot < 0 or slot >= 4 or h.build.slots[slot] < 0: return false
			var sid: int = h.build.slots[slot]
			var need: int = a.cost(slot)
			if h.mp - already_mana < need:
				b.notice.emit("%s 队列累计法力不足（需 %d / 预留后余 %d）" % [h.name, need, maxi(0, floori(h.mp - already_mana))])
				return false
			if append:
				var qcount := planned_skill_count(idx, slot)
				if sid == R.SHRAPNEL:
					if h.get("ammo", 3) - qcount <= 0:
						b.notice.emit("%s 榴霰弹剩余充能不足以再次排队" % h.name)
						return false
				elif qcount > 0:
					b.notice.emit("%s 该技能已在队列中，冷却前无法重复排入" % h.name)
					return false
		elif act.begins_with("item_"):
			var slot := int(act.get_slice("_", 1))
			if slot >= 0 and slot < 6 and h.build.gear[slot] >= 0:
				var need: int = b.Items.cost(h.build.gear[slot])
				if h.mp - already_mana < need:
					b.notice.emit("%s 队列累计法力不足（道具需 %d / 预留后余 %d）" % [h.name, need, maxi(0, floori(h.mp - already_mana))])
					return false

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

	var prev_stun_q: bool = b.allow_stunned_queue
	b.allow_stunned_queue = frozen or append
	var ok := super(b,h,saved,append,frozen)
	b.allow_stunned_queue = prev_stun_q
	if not ok: return false
	if frozen and h.stun > 0.0 and act not in ["stop", "stance", "guard"]:
		b.notice.emit("%s 眩晕中 · 指令已预排，解控后立即执行" % h.name)
	accepted.emit(h,saved.action,saved.point,saved.target)
	return true


func advance(b) -> void:
	# Execute independent queued potions first on unpause without disturbing main plans.
	for idx in _potions.keys():
		var h: Dictionary = b.unit_at(idx)
		if h.is_empty() or h.hp <= 0:
			_potions.erase(idx)
			continue
		if h.stun > 0.0:
			continue
		var act: String = _potions[idx]
		_potions.erase(idx)
		var p_idx := 0 if act == "potion" else 1
		var a = b.actors[idx]
		if a.use_potion(p_idx):
			h.potions_used += 1
			a.project_order()
	super(b)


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
