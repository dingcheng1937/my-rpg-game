extends "res://scenes/hunt/tests/draft_progression_test.gd"
## Replay two memorised walking routes. The Hunt pilot handles visible targets
## and dodges. The live launcher owns starting gear, objective events and pauses.
const Main = preload("res://scenes/adventure/main.tscn")
const ROUTES := {
	"res://scenes/adventure/maps/starfall.tscn": ["EastWatch", "Crossing", "Merchant", "Oak", "SouthCamp", "Start", "Summit"],
	"res://scenes/adventure/maps/dusk.tscn": ["EastWatch", "River", "Ruin", "Merchant", "Raider", "Hollow", "Summit"],
}
const PLAY_SEED := 23
var game
var casts := 0


func _initialize() -> void:
	await preload("res://tools/wave_trial/headless.gd").silence(self)
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	var played := 0
	var remaining := ROUTES.duplicate()
	if game.battle != null:
		for map in game.maps.size():
			if map > 0:
				game.new_run(PLAY_SEED)
				game._act("switch_map")
			var file: String = game.maps[game.map_index].resource_path
			if not remaining.erase(file): continue
			for hero in 3:
				if not _play_route(hero, ROUTES[file]):
					push_error("Playthrough failed for %s, hero %d" % [file, hero])
					failures += 1
				played += 1
	game.free()
	if not remaining.is_empty():
		push_error("Missing playthrough maps %s" % [remaining.keys()])
		failures += 1
	print("Adventure playthrough: %d runs, %d failures" % [played, failures])
	quit(1 if failures else 0)


func _play_route(hero: int, route: Array) -> bool:
	game.new_run(PLAY_SEED)
	game._draft.seed = PLAY_SEED
	game._act("hero", hero)
	var b = game.battle
	var run = game.loadout
	if game.hero_index != hero or not run.forge(79, true, true): return false
	b.cue.connect(_count_cast)
	game._act("go")
	waypoint = 0
	boxes = 0
	picks = 0
	drinks = 0
	casts = 0
	for tick in 3000:
		if b.phase != "fight": break
		if game.screen == "draft":
			var choice: int = run.choices.find(run.slots[0])
			game._skill_action("choose", maxi(0, choice))
			picks += 1
			continue
		if game.screen == "equip_pick":
			var slot := -1
			for i in 6:
				if run.slots[i] < 0 and run.fits_slot(run.fresh_skill,i):
					slot = i
					break
			game._skill_action("put_skill" if slot >= 0 else "store", slot)
			continue
		if tick % 2 == 0: _travel(b, route)
		game._process(0.1)
	var won: bool = b.phase == "won" and game.screen == "won" and b.adventure.unlocked and b.boss_kills == 1
	print("%s %s %s %.1fs Lv.%d goals=%d/%d kills=%d boxes=%d picks=%d casts=%d drinks=%d HP=%d route=%s pos=%s" % [
		b.adventure.title,b.hero.name,b.phase,b.clock,run.level,b.adventure.completed,b.adventure.required,
		b.kills,boxes,picks,casts,drinks,b.hero.hp,route[waypoint],b.hero.pos])
	return won and picks > 0 and boxes > 0 and casts > 0


func _count_cast(kind: String, _pos: Vector2, _to: Vector2, _value: float) -> void:
	if kind.begins_with("cast_"): casts += 1


# Use the same stat preview that a player sees while dragging an item.
# Return (index in the offered items, destination slot), keeping boots in slot 2.
func _best_item(offers: Array) -> Vector2i:
	var run = game.loadout
	var best := _score(run.stats)
	var result := Vector2i(0,-1)
	for i in offers.size():
		for slot in [0,1,3,4,5]:
			var preview: Array = run.gear.duplicate()
			preview[slot] = offers[i]
			var score := _score(run.stats_for(preview))
			if score > best:
				best = score
				result = Vector2i(i, slot)
	return result


func _prepare_for_boss() -> void:
	var run = game.loadout
	for id in [42,40,40]:
		var slot := _best_item([id]).y
		if slot >= 0 and run.forge(id): run.equip(run.bag.size()-1,slot)
	game.battle.sync_stats()


func _travel(b, route: Array) -> void:
	var h: Dictionary = b.hero
	if h.stun > 0 or h.cast != "": return
	if not b.nearest_chest().is_empty():
		game._act("open")
		if game.gear._offers.size() != 3:
			failures += 1
			return
		var chosen := _best_item(game.gear._offers)
		game.gear._take(chosen.x, chosen.y)
		boxes += 1
	if h.hp < h.max_hp * 0.68 and b.use_potion(0): drinks += 1
	elif h.mp < h.max_mp * 0.42 and h.hp > h.max_hp * 0.75 and b.use_potion(1): drinks += 1
	var target := _priority_target(b)
	if not target.is_empty() and b.visible_at(target.pos):
		if target.cast == "rush":
			var path := Geometry2D.get_closest_point_to_segment(h.pos,target.pos,target.aim)
			if h.pos.distance_to(path) < 25:
				var side: Vector2 = target.dir.orthogonal() * 75
				if (h.pos + side).distance_to(target.home) > (h.pos - side).distance_to(target.home):
					side = -side
				b.move_to(h.pos + side)
				return
		_fight(b,target)
		return
	for box in b.chests:
		if h.pos.distance_to(box.pos) < 300 and b.visible_at(box.pos):
			b.move_to(box.pos)
			return
	var point: Vector2 = b.adventure.sites[route[waypoint]].pos
	if h.pos.distance_to(point) < 90 and waypoint + 1 < route.size():
		waypoint += 1
		point = b.adventure.sites[route[waypoint]].pos
		if waypoint == route.size() - 1: _prepare_for_boss()
	if not b.moving or b.destination != point: b.move_to(point)


func _retreat(b, target: Dictionary, distance: float) -> Vector2:
	var point := super(b,target,distance)
	if not target.boss or point.distance_to(b.adventure.boss_pos) < 375: return point
	# Circle the guardian instead of pulling it out of its camp.
	var side: Vector2 = target.pos.direction_to(b.hero.pos).orthogonal() * distance
	return b.hero.pos.move_toward(b.adventure.boss_pos, distance*0.5) + side
