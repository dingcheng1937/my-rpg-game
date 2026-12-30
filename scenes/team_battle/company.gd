extends RefCounted
## A recruit's number is persistent across lineup edits and determines tied spell priority.
## The rival is always generated from the challenge, never from the player's choices.
const Data = preload("res://scenes/team_battle/roster.gd")
const CAPACITY := 5
var limit := 3
var level := 1
var rival := "mage"
var roster := []
var enemies := []
var slots := [[],[],[],[]]
var _vacancies := {}

func configure(hero: String, total: int, rank: int, enemy: String) -> void:
	assert(hero in Data.HEROES and enemy in Data.HEROES)
	assert(total in [3,10] and rank in Data.LEVELS)
	var reset := roster.is_empty() or limit != total
	limit = total
	level = rank
	rival = enemy
	if reset:
		roster = [hero]
		while roster.size() < limit: roster.append("")
		slots = [[],[],[],[]]
		_vacancies.clear()
		slots[1 if hero == "vanguard" else 0].append(0)
	elif roster[0] != hero:
		roster[0] = hero
		arrange()
	enemies = [enemy,"guard","sniper"]
	if limit == 10:
		enemies = [enemy,"guard","sniper","guard","healer","guard","sniper","guard","sniper",
			"sniper" if enemy == "vanguard" else "guard"]
	# The 10v10 shield challenge keeps the enemy leader in the central row.
	if limit == 10 and enemy == "vanguard":
		enemies = [enemy,"guard","healer","guard","sniper","guard","healer","guard","sniper","sniper"]
		slots[2] = [3,5,0,1,7]
		slots[3] = [8,4,6,9,2]
		return
	slots[2] = []
	slots[3] = []
	for id in enemies.size(): _auto_place(id,enemies[id],2,3)

func signature() -> String:
	return "%d-%d-%s" % [limit,level,rival]

func recruited() -> int:
	return roster.size() - roster.count("") - 1

func full() -> bool:
	return roster.size() == limit and "" not in roster

func _auto_place(id: int, kind: String, front: int, back: int) -> void:
	var melee := kind in ["guard","vanguard"]
	var col := front if melee else back
	if slots[col].size() == CAPACITY: col = back if melee else front
	slots[col].append(id)

func arrange() -> void:
	slots[0] = []
	slots[1] = []
	_vacancies.clear()
	# Reserve front slots for melee before placing a ranged overflow.
	for melee in [true,false]:
		for id in roster.size():
			if roster[id] == "" or (roster[id] in ["guard","vanguard"]) != melee: continue
			_auto_place(id,roster[id],1,0)

func hire(kind: String) -> bool:
	var id := roster.find("")
	if id <= 0 or kind not in Data.TROOPS: return false
	roster[id] = kind
	if _vacancies.has(id):
		var spot: Vector2i = _vacancies[id]
		_vacancies.erase(id)
		if slots[spot.x].size() < CAPACITY:
			slots[spot.x].insert(mini(slots[spot.x].size(),spot.y),id)
			return true
	_auto_place(id,kind,1,0)
	return true

func remove(id: int) -> bool:
	if id <= 0 or id >= roster.size() or roster[id] == "": return false
	for col in [0,1]:
		var row: int = slots[col].find(id)
		if row < 0: continue
		_vacancies[id] = Vector2i(col,row)
		slots[col].remove_at(row)
		roster[id] = ""
		return true
	return false

func replace(id: int, kind: String) -> bool:
	if id <= 0 or id >= roster.size() or kind not in Data.TROOPS or roster[id] == "": return false
	roster[id] = kind
	return true

func fill() -> void:
	var desired := ["guard","healer"]
	if limit == 10:
		desired = ["guard","sniper","guard","healer","guard","sniper","guard","sniper","guard"]
	if limit == 10 and roster[0] == "mage":
		desired = ["guard","sniper","guard","sniper","guard","healer","guard","healer","guard"]
	if roster[0] == "vanguard": desired[desired.rfind("guard")] = "sniper"
	for k in roster.slice(1): desired.erase(k)
	for k in desired:
		if full(): break
		hire(k)
	arrange()

func formation() -> Array:
	var cols := [[],[],[],[]]
	for col in 4:
		for id in slots[col]:
			cols[col].append(roster[id] if col < 2 else enemies[id])
	return cols

func at(pos: Vector2i) -> int:
	if pos.x not in [0,1] or pos.y < 0 or pos.y >= slots[pos.x].size(): return -1
	return slots[pos.x][pos.y]

func move(from: Vector2i, to: Vector2i) -> bool:
	var id := at(from)
	if id < 0 or to.x not in [0,1] or to.y < 0 or to == from: return false
	var other := at(to)
	if other >= 0:
		slots[from.x][from.y] = other
		slots[to.x][to.y] = id
	else:
		if to.y != slots[to.x].size() or to.y >= CAPACITY: return false
		if to.x == from.x and from.y == to.y-1: return false
		slots[from.x].remove_at(from.y)
		slots[to.x].append(id)
	return true

func snapshot() -> Dictionary:
	return {"key":signature(),"roster":roster.duplicate(),"slots":slots.duplicate(true),
		"level":level,"teams":formation()}

func restore(saved: Dictionary) -> bool:
	if saved.is_empty() or saved.key != signature(): return false
	roster = saved.roster.duplicate()
	slots[0] = saved.slots[0].duplicate()
	slots[1] = saved.slots[1].duplicate()
	_vacancies.clear()
	return true
