extends RefCounted
## One expedition, independent of the default survival game and its save data.

const Field = preload("res://prototypes/expedition/field.gd")
const Stage = Field.Stage
enum Phase { TITLE, FIGHT, REWARD, FORK, VICTORY, DEFEAT }
enum Route { NONE, FIRE, ELITE }
const RECOVERY_PERCENT := 30

var field := Field.new()
var phase := Phase.TITLE
var route := Route.NONE
var seed_value := 0
var health: Array[int] = []
var boons: Array[int] = []
var offers: Array[int] = []
var logbook: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func begin(value: int) -> void:
	seed_value = value
	_rng.seed = value
	route = Route.NONE
	health.assign(Field.MAX_HP)
	boons.clear()
	offers.clear()
	logbook.clear()
	_enter(Stage.OUTPOST)


func _enter(stage: Field.Stage) -> void:
	field.prepare(stage, health, boons)
	phase = Phase.FIGHT


func resolve() -> bool:
	if phase != Phase.FIGHT or field.result.is_empty(): return false
	var won := field.result == "won"
	for i in field.party:
		health[i] = int(field.units[i].hp)
	logbook.append({
		"stage": field.stage, "won": won, "seconds": field.elapsed,
		"hp": field.squad_status().hp, "health": health.duplicate(),
		"interrupts": field.interrupts, "strikes": field.strikes, "dodges": field.dodges,
	})
	if not won:
		phase = Phase.DEFEAT
	elif field.stage == Stage.PASS:
		phase = Phase.VICTORY
	else:
		# Identical floor for wounded and downed allies. Letting someone fall
		# should never grant a better heal than keeping them alive.
		for i in health.size():
			health[i] = maxi(health[i], ceili(Field.MAX_HP[i] * RECOVERY_PERCENT / 100.0))
		_roll()
		phase = Phase.REWARD
	return true


func _roll() -> void:
	# Guarantee both an active skill and a passive option while possible.
	# Use only the run RNG, never the animation or global random stream.
	offers.clear()
	var pool := range(Field.BOONS.size())
	for id in boons: pool.erase(id)
	for skills in [true, false]:
		var group := pool.filter(func(id): return (id <= Field.Boon.NOVA) == skills)
		if not group.is_empty():
			var chosen: int = group[_rng.randi_range(0, group.size() - 1)]
			offers.append(chosen)
			pool.erase(chosen)
	offers.insert(_rng.randi_range(0, offers.size()), pool[_rng.randi_range(0, pool.size() - 1)])


func claim(index: int) -> bool:
	if phase != Phase.REWARD or index < 0 or index >= offers.size(): return false
	boons.append(offers[index])
	offers.clear()
	match field.stage:
		Stage.OUTPOST: _enter(Stage.CROSSING)
		Stage.CROSSING: phase = Phase.FORK
		Stage.ELITE: _enter(Stage.PASS)
	return true


func travel(path: Route) -> bool:
	if phase != Phase.FORK or path not in [Route.FIRE, Route.ELITE]: return false
	route = path
	if route == Route.FIRE:
		health.assign(Field.MAX_HP)
		_enter(Stage.PASS)
	else:
		_enter(Stage.ELITE)
	return true
