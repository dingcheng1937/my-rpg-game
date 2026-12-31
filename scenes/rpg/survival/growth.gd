extends RefCounted
## One award queue per team. Which member scored the kill never advances the
## map, loot or skill RNG of another member.
const Book = preload("res://scenes/hunt/skill_book.gd")
var pending: Array[int] = []
var choices: Array[int] = []
var picks := 0
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_rng.seed = seed_value ^ 0x47524F57


func share(b, source) -> void:
	# Hunt just credited one build. Mirror totals, never award the kill again.
	pending.append_array(source.pending_levels)
	source.pending_levels.clear()
	for member in b.actors:
		var build = member.loadout
		build.xp = source.xp
		if build.level != source.level:
			build.level = source.level
			build._rebuild()
		member.sync_stats()


func rank_after(h: Dictionary, id: int) -> int:
	if not h.has("build"): return 0
	if pending.is_empty() or h.hp <= 0 or id < 0 or id >= h.build.group_count: return 0
	var need: int = h.build.next_requirement(id)
	if need == 0 or need > pending.front(): return 0
	return h.build.learned_rank(id) + 1


func deal(party: Array) -> void:
	if pending.is_empty() or not choices.is_empty(): return
	var pool: Array[int] = []
	var upgrades: Array[int] = []
	var fresh: Array[int] = []
	for id in Book.ALL.size():
		var best := 0
		for h in party:
			var rank := rank_after(h,id)
			best = maxi(best,rank)
			if rank > 1 and h.build.equipped(id) and id not in upgrades: upgrades.append(id)
		if best == 0: continue
		pool.append(id)
		if best == 1: fresh.append(id)
	# Keep a useful upgrade and a discovery when both exist.
	for candidates in [upgrades,fresh]:
		if not candidates.is_empty():
			var pick: int = candidates[_rng.randi_range(0,candidates.size()-1)]
			pool.erase(pick)
			choices.append(pick)
	while choices.size() < 3 and not pool.is_empty():
		choices.append(pool.pop_at(_rng.randi_range(0,pool.size()-1)))
	for i in range(choices.size()-1,0,-1):
		var j := _rng.randi_range(0,i)
		var tmp := choices[i]
		choices[i] = choices[j]
		choices[j] = tmp


func sockets(id: int) -> Array:
	return [4,5] if Book.ALL[id].target == "passive" else [0,1,2,3]


func suggested(h: Dictionary, id: int) -> int:
	var slot: int = h.build.slots.find(id)
	if slot >= 0: return slot
	for i in sockets(id):
		if h.build.slots[i] == -1: return i
	return -1


func learn(b, id: int, index: int, slot := -1) -> bool:
	if b.phase != "fight" or id not in choices or index < 0 or index >= b.party.size(): return false
	var h: Dictionary = b.party[index]
	var rank := rank_after(h,id)
	if not rank: return false
	var build = h.build
	var equipped: int = build.slots.find(id)
	if slot < 0: slot = suggested(h,id)
	if slot not in sockets(id) or (equipped >= 0 and equipped != slot): return false
	build.known[id] = rank
	build.slots[slot] = id
	build.sync_skills()
	b.actors[index].skill_changed()
	b.notice.emit("%s  ·  %s  Lv.%d" % [h.name,Book.ALL[id].name,rank])
	picks += 1
	choices.clear()
	pending.pop_front()
	deal(b.party)
	return true
