extends RefCounted
## The unit's active order stays in the simulation. Only unexecuted commands
## live here. Queues never retain actors, targets, or a reference to the world.

var _pending := {}
var _replace := {}

func plans_for(index: int) -> Array:
	return _pending.get(index, [])

func replaces_active(index: int) -> bool:
	return _replace.has(index)

func clear(index: int) -> void:
	_pending.erase(index)
	_replace.erase(index)

func _in_progress(h: Dictionary) -> bool:
	return h.order != "idle"

func issue(b, h: Dictionary, order: Dictionary, append: bool, frozen: bool) -> bool:
	var i: int = h.party_index
	if h.hp <= 0 or b.phase != "fight": return false
	var busy: bool = _in_progress(h) or _pending.has(i)
	if not frozen and not (append and busy):
		if not _run(b,h,order): return false
		clear(i)
		return true
	if not append:
		# Replace this hero's plan, never the order already in progress while
		# time is stopped. In particular, don't interrupt a windup or heal yet.
		if not b.can_command_for(h,order.action,order.point,order.target): return false
		clear(i)
		_replace[i] = true
	if not _pending.has(i): _pending[i] = []
	_pending[i].append(order)
	return true

func _run(b, h: Dictionary, order: Dictionary) -> bool:
	var action: String = order.action
	if action == "stance": action = "guard"
	return b.command_for(h,action,order.point,order.target)

func advance(b) -> void:
	if _pending.is_empty(): return
	for h: Dictionary in b.command_units():
		var i: int = h.party_index
		if not _pending.has(i): continue
		if h.hp <= 0:
			clear(i)
			continue
		if _in_progress(h) and not _replace.has(i): continue
		var commands: Array = _pending[i]
		if h.stun > 0 and not commands.front().action in ["stop","stance"]: continue
		_replace.erase(i)
		while not commands.is_empty():
			var order: Dictionary = commands.pop_front()
			if _run(b,h,order): break
			b.notice.emit("%s 的指令已失效，已跳过" % h.name)
		if commands.is_empty(): clear(i)
