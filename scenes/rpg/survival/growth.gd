extends RefCounted
## One award queue per team. Which member scored the kill never advances the
## map, loot or skill RNG of another member.
const Book = preload("res://scenes/hunt/skill_book.gd")
const Arsenal = preload("res://scenes/hunt/classic/arsenal.gd")
const Rogue = preload("res://scenes/rpg/survival/rogue_book.gd")
var rogue := false
var rows := Arsenal._rows()
var pending: Array[int] = []
var choices: Array[int] = []
var picks := 0
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int, use_rogue := false) -> void:
	rogue = use_rogue
	if rogue: rows = Rogue.rows()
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
	if rogue and (id<Rogue.CALL or ((pending.front() in Rogue.ULT_LEVELS)!=(id>=Rogue.CULL))): return 0
	var need: int = h.build.next_requirement(id)
	if need == 0 or need > pending.front(): return 0
	return h.build.learned_rank(id) + 1


func deal(party: Array) -> void:
	if pending.is_empty() or not choices.is_empty(): return
	if rogue:
		_rogue_hand(party)
		return
	var pool: Array[int] = []
	var upgrades: Array[int] = []
	var fresh: Array[int] = []
	# Preserve the original trio's seeded opening hand. From the next
	# draft onwards even a woodland-only party can learn all 34 groups.
	var has_opening := party.any(func(h): return h.hero_id in Arsenal.Profiles.PURSUERS)
	var count: int = party.front().build.group_count if has_opening or picks>0 else Book.ALL.size()
	for id in count:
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
	# A party setting out with the 6.83d heroes sees a skill from their
	# schools on the first draw, without replacing an eligible upgrade.
	if has_opening and picks==0 and not choices.any(_signature):
		var options := pool.filter(_signature)
		if not options.is_empty():
			var pick: int = options[_rng.randi_range(0,options.size()-1)]
			pool.erase(pick)
			choices.append(pick)
	while choices.size() < 3 and not pool.is_empty():
		choices.append(pool.pop_at(_rng.randi_range(0,pool.size()-1)))
	for i in range(choices.size()-1,0,-1):
		var j := _rng.randi_range(0,i)
		var tmp := choices[i]
		choices[i] = choices[j]
		choices[j] = tmp


func equipped_skills(party: Array) -> Dictionary:
	var equipped := {}
	for h in party:
		if h.hp<=0: continue
		for id in h.build.slots:
			if id>=0: equipped[id] = true
	return equipped


func _draw(candidates: Array) -> void:
	if not candidates.is_empty():
		choices.append(candidates[_rng.randi_range(0,candidates.size()-1)])


func _rogue_hand(party: Array) -> void:
	var equipped := equipped_skills(party)
	var legal := []
	var upgrades := []
	var fresh := []
	var ultimate: bool = pending.front() in Rogue.ULT_LEVELS
	for id in range(Rogue.CULL if ultimate else Rogue.CALL,Rogue.END if ultimate else Rogue.CULL):
		var learned := false
		for h in party:
			if h.hp<=0: continue
			if h.build.learned_rank(id)>0: learned = true
			var rank := rank_after(h,id)
			if rank==0: continue
			if id not in legal: legal.append(id)
			if rank>1 and (ultimate or h.build.equipped(id)) and id not in upgrades:
				upgrades.append(id)
		if not learned and id in legal: fresh.append(id)
	if ultimate:
		# Reserve one upgrade across the entire hand. When the squad split
		# its first two picks, keep the other two schools fully random.
		var preferred := -1
		if not upgrades.is_empty():
			var pick := 0 if upgrades.size()==1 else _rng.randi_range(0,upgrades.size()-1)
			preferred = upgrades[pick]
		for school in range(6,9):
			var pool := legal.filter(func(id): return Rogue.school(id)==school)
			_draw([preferred] if preferred in pool else pool)
		return
	_draw(fresh.filter(func(id): return not Rogue.combo(id,equipped).is_empty()))
	if pending.front()==2:
		_draw(fresh.filter(func(id): return id in Rogue.RESCUE and id not in choices))
	else:
		_draw(upgrades)
	while choices.size()<3 and choices.size()<legal.size():
		var schools := choices.map(Rogue.school)
		var available := fresh.filter(func(id): return id not in choices)
		if available.is_empty(): available = legal.filter(func(id): return id not in choices)
		var different := available.filter(func(id): return Rogue.school(id) not in schools)
		_draw(available if different.is_empty() else different)


func _signature(id: int) -> bool:
	return id in Book.SHADOW_GROUPS or id in Book.MAGE_GROUPS


func sockets(id: int) -> Array:
	return [4,5] if rows[id].target == "passive" else [0,1,2,3]


func _occupied(h: Dictionary, id: int) -> int:
	for action in Book.ACTION_GROUPS.get(id,[id]):
		var index: int = h.build.slots.find(action)
		if index>=0: return index
	return -1


func suggested(h: Dictionary, id: int) -> int:
	var slot := _occupied(h,id)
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
	var equipped := _occupied(h,id)
	if slot < 0: slot = suggested(h,id)
	if slot not in sockets(id) or (equipped >= 0 and equipped != slot): return false
	build.known[id] = rank
	# Upgrading Shadowraze must not replace an equipped mid/far action.
	if equipped<0: build.slots[slot] = id
	build.sync_skills()
	b.actors[index].skill_changed()
	var row: Dictionary = build.skill_rows[id]
	b.notice.emit("%s  ·  %s  Lv.%d" % [h.name,row.get("group_name",row.name),rank])
	picks += 1
	choices.clear()
	pending.pop_front()
	deal(b.party)
	return true
