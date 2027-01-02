extends "res://scenes/rpg/survival/orders.gd"
## Enhanced tactical pause queue for the Pause Lab prototype:
## 1) Independent instant potion slot (NEVER overwrites queued move/attack/cast orders!)
## 2) Live toggle between 2A (preview + execute on first unpaused tick) and 2B (instant heal during pause)
## 3) Cumulative mana & duplicate-skill/ammo pre-check during pause (including Shift-queues)
## 4) Allows pre-queueing orders for STUNNED heroes while paused (executes on first unstunned tick!)

const R = preload("res://scenes/rpg/survival/rogue_book.gd")

var instant_potion_on_pause := false # false = 2A preview/unpause-tick; true = 2B immediate during pause
var _potions := {} # party_index -> "potion" | "mana"


func clear(index: int) -> void:
	super(index)


func clear_all(index: int) -> void:
	super.clear(index)
	_potions.erase(index)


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


func issue(b, h: Dictionary, order: Dictionary, append: bool, frozen: bool) -> bool:
	if b.blocked():
		return false
	var idx: int = h.party_index
	var act: String = order.action

	# Independent potion handling (NEVER overwrites main tactical plan!)
	if act in ["potion", "mana"]:
		if h.get("temporary", false) or h.hp <= 0:
			return false
		var a = b.actors[idx]
		var p_idx := 0 if act == "potion" else 1
		var label := "生命" if p_idx == 0 else "法力"
		if a.loadout.potions[p_idx] <= 0:
			b.notice.emit("%s药剂已用完" % label)
			return false
		if a.potion_cd > b.EPS:
			b.notice.emit("药剂冷却还剩 %.1f 秒" % a.potion_cd)
			return false
		var cur_val: float = h.hp if p_idx == 0 else h.mp
		var max_val: float = h.max_hp if p_idx == 0 else h.max_mp
		if cur_val >= max_val - b.EPS:
			b.notice.emit("%s已满，无需饮用" % label)
			return false
		if not frozen:
			if h.stun > 0:
				b.notice.emit("眩晕中，无法使用药剂")
				return false
			if not a.use_potion(p_idx):
				return false
			h.potions_used += 1
			a.project_order()
			accepted.emit(h, act, h.pos, -1)
			return true
		# While paused:
		if instant_potion_on_pause:
			# Mode 2B: instant heal during pause (still obeys stun & 8s CD, keeps main queue!)
			if h.stun > 0:
				b.notice.emit("眩晕中无法立刻喝药（可切换 2A 预排模式在解控后饮用）")
				return false
			if not a.use_potion(p_idx):
				return false
			h.potions_used += 1
			a.project_order()
			b.notice.emit("[2B 暂停直效] %s 立刻喝下%s药剂（主指令队列保留）" % [h.name, label])
			accepted.emit(h, act, h.pos, -1)
			return true
		else:
			# Mode 2A: toggle independent preview potion slot (executes on first unpaused tick!)
			if _potions.get(idx, "") == act:
				_potions.erase(idx)
				b.notice.emit("[2A 预回复] 已取消 %s 的待饮%s药剂" % [h.name, label])
				return true
			_potions[idx] = act
			var suffix := "（眩晕结束后饮用）" if h.stun > 0 else "（解停首帧生效，不覆盖主指令）"
			b.notice.emit("[2A 预回复] %s 已预约%s药剂%s" % [h.name, label, suffix])
			accepted.emit(h, act, h.pos, -1)
			return true

	# Cumulative mana & duplicate-cast validation while paused or Shift-queueing
	if (frozen or append) and not h.get("temporary", false):
		var a = b.actors[idx]
		var already_mana := planned_mana(b, idx) if append else 0
		if act == "cast" or act.begins_with("skill_"):
			var slot := 0 if act == "cast" else int(act.get_slice("_", 1))
			if slot < 0 or slot >= 4 or h.build.slots[slot] < 0:
				return false
			var sid: int = h.build.slots[slot]
			var need: int = a.cost(slot)
			if h.mp - already_mana < need:
				b.notice.emit("%s 队列累计法力不足（还需 %d / 预留后余 %d）" % [h.name, need, maxi(0, floori(h.mp - already_mana))])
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

	# Pass paused/queue context to battle so stunned heroes CAN pre-queue orders while paused!
	var prev_queue_flag: bool = b.allow_stunned_queue
	b.allow_stunned_queue = frozen or append
	var ok := super(b, h, order, append, frozen)
	b.allow_stunned_queue = prev_queue_flag
	if ok and frozen and h.stun > 0 and act not in ["stop", "stance", "guard"]:
		b.notice.emit("%s 眩晕中 · 指令已预排，解控瞬间自动执行！" % h.name)
	return ok


func advance(b) -> void:
	# 1) Execute independent queued potions FIRST on unpause (without replacing main plan!)
	for idx in _potions.keys():
		var h: Dictionary = b.unit_at(idx)
		if h.is_empty() or h.hp <= 0:
			_potions.erase(idx)
			continue
		if h.stun > 0:
			continue # Wait until unstunned!
		var act: String = _potions[idx]
		_potions.erase(idx)
		var p_idx := 0 if act == "potion" else 1
		var a = b.actors[idx]
		if a.use_potion(p_idx):
			h.potions_used += 1
			a.project_order()
	# 2) Run normal command queue
	super(b)
