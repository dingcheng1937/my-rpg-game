extends RefCounted
## Existing Hunt skills and threat geometry expect a single hero. Give each
## action its own actor/target view, never rewrite the world's selected hero.
const EnemyAI = preload("res://scenes/hunt/enemy_ai.gd")
const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const Hunt = preload("res://scenes/hunt/battle.gd")
const WORLD_SIZE := Hunt.WORLD_SIZE
const FOOT_CLEARANCE := Hunt.FOOT_CLEARANCE
const FIELD_MARGIN := Hunt.FIELD_MARGIN
const SLAM_RADIUS := Hunt.SLAM_RADIUS
const EPS := Hunt.EPS

var world
var hero: Dictionary
var loadout
var clock: float
var cue: Signal
var obstacles: Array
var enemies: Array
var spells
var item_effects
var _by_squad: Dictionary
var blocked_shots := 0
signal silent_cue(kind: String, pos: Vector2, to: Vector2, value: float)

func _init(b, member: Dictionary) -> void:
	world = b
	hero = member
	# A temporary target still gets a threat view, but no gear can charge
	# from a cast against it.
	loadout = member.get("build",{"_worn":[]})
	clock = b.clock
	cue = b.cue
	obstacles = b.obstacles
	enemies = b.enemies
	spells = b.spells
	item_effects = b.item_effects
	_by_squad = b._by_squad

func skill_id(i: int) -> int:
	return loadout.slots[i]

func radius(i: int) -> float:
	return loadout.skill_rows[skill_id(i)].radius

func power(i: int) -> int:
	var id := skill_id(i)
	var bonus := int(loadout.stats.agility) if id == Hunt.Book.ARROW else 0
	return loadout.skill_rows[id].power[loadout.ranks[i]-1] + bonus

func reach(i: int) -> float:
	return Hunt.Combat.reach(loadout, skill_id(i))

func deal(unit: Dictionary, amount: float, kind := "magic") -> float:
	return world.strike(hero, unit, amount, kind)

func leaping() -> bool:
	return hero.cast_time > 0 and hero.get("action",-1) == Hunt.Book.LEAP

func enemy(id: int) -> Dictionary:
	return world.enemy(id)

func is_blocked(a: Vector2, b: Vector2) -> bool:
	return world.is_blocked(a,b)

func _patient(u: Dictionary) -> Dictionary:
	return world._patient(u)

func _outside(pos: Vector2, previous: Vector2) -> Vector2:
	return world._outside(pos,previous)

func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
	world._walk(u,goal,speed,dt)

func _cancel(u: Dictionary) -> void:
	world._cancel(u)

func _hurt(amount: float, label: String, spell: bool) -> void:
	world.wound(hero, amount, label, spell)
