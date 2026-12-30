extends RefCounted
## Generated from data/dota/replica/*.json by python tools/dota/replica.py --write.
## Complete Dota 1 (OpenDotA 6.83d) numeric catalog. Edit the reference tables, not this file.

const BASE := "res://data/dota/replica/"
const COUNTS := {
	"heroes": 112,
	"abilities": 4374,
	"units": 1923,
	"items": 997,
	"shop": 192,
	"recipes": 92,
	"lane_creeps": 3,
	"neutral_units": 123
}
static var _cache := {}

static func load_table(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var path := BASE + name + ".json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Replica catalog missing: " + path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	var result: Dictionary = parsed if parsed is Dictionary else {}
	_cache[name] = result
	return result

static func hero(id: String) -> Dictionary:
	return load_table("heroes").get(id, {})

static func ability(id: String) -> Dictionary:
	return load_table("abilities").get(id, {})

static func unit(id: String) -> Dictionary:
	return load_table("units").get(id, {})

static func item(id: String) -> Dictionary:
	return load_table("items").get("items", {}).get(id, {})

static func shop() -> Array:
	return load_table("items").get("shop", [])

static func recipes() -> Array:
	return load_table("items").get("recipes", [])

static func lane_creep(kind: String) -> Dictionary:
	return load_table("creeps").get("lane", {}).get(kind, {})

static func neutral_units() -> Dictionary:
	return load_table("creeps").get("neutral", {})

static func hero_skills(id: String) -> Array:
	return hero(id).get("skills", [])
