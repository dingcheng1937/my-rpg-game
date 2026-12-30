extends RefCounted
## Runtime catalog for the complete Dota 1 (6.83d) replica.
## Reads the verified reference-derived JSON files under res://data/dota/replica/.

const Replica = preload("res://scenes/frontline/replica_data.gd")
const BASE := "res://data/dota/replica/"
static var _cache := {}

static func table(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var f := FileAccess.open(BASE + name + ".json", FileAccess.READ)
	if f == null:
		push_warning("Dota catalog missing: " + name)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	var result: Dictionary = parsed if parsed is Dictionary else {}
	_cache[name] = result
	return result

static func behaviors() -> Dictionary:
	return table("skill_behavior")

static func behavior(skill_id: String) -> Dictionary:
	return behaviors().get(skill_id, {})

static func heroes() -> Dictionary:
	return Replica.load_table("heroes")

static func hero(hero_id: String) -> Dictionary:
	return heroes().get(hero_id, {})

static func abilities() -> Dictionary:
	return Replica.load_table("abilities")

static func ability(skill_id: String) -> Dictionary:
	return abilities().get(skill_id, {})

static func shop() -> Array:
	return Replica.load_table("items").get("shop", [])

static func recipes() -> Array:
	return Replica.load_table("items").get("recipes", [])

static func lane_creeps() -> Dictionary:
	return Replica.load_table("creeps").get("lane", {})

static func neutral_units() -> Dictionary:
	return Replica.load_table("creeps").get("neutral", {})

static func hero_list() -> Array:
	var out: Array = []
	for id in heroes().keys():
		out.append(heroes()[id])
	out.sort_custom(func(a, b): return String(a.name) < String(b.name))
	return out

static func hero_by_name(text: String) -> Dictionary:
	for h in heroes().values():
		if h.name == text or h.english == text or h.id == text:
			return h
	return {}

static func find(text: String) -> Array:
	var q := text.strip_edges().to_lower()
	var out: Array = []
	if q.is_empty(): return out
	for h in hero_list():
		var hay := "%s %s %s %s" % [h.id, h.name, h.english, h.get("tavern", "")]
		if hay.to_lower().contains(q):
			out.append({"kind": "hero", "id": h.id, "name": h.name, "sub": h.english})
	for sid in behaviors():
		var r = behaviors()[sid]
		if String(r.name).to_lower().contains(q):
			out.append({"kind": "skill", "id": sid, "name": r.name, "sub": r.hero_name})
	for item in shop():
		var hay2 := "%s %s %s" % [item.id, item.name, item.desc]
		if hay2.to_lower().contains(q):
			out.append({"kind": "item", "id": item.id, "name": item.name, "sub": str(item.price)})
	return out
