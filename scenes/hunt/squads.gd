extends RefCounted
## Placement and combat budgets for the open field. A squad keeps the level
## assigned when it enters the map, including after disengaging from a fight.
const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const WORLD_SIZE := Vector2(4800, 3300)
const SPAWN := WORLD_SIZE / 2.0
const CAMPS := 37
const OPENING := [SPAWN+Vector2(290,-72), SPAWN+Vector2(-360,90), SPAWN+Vector2(425,180)]
const OPENING_LEVELS := [1, 2, 5]
# Keep the first captain within arrow reach and the second escort in sight.
# The closest possible pair of homes is farther apart than two escort rings
# plus one alert radius. The clearings also stay out of the random tree belt.
const CLEARINGS := [Rect2(278,-105,9,9),Rect2(-380,65,45,54),Rect2(419,196,10,5)]
const LAYOUTS := [
	["GGG", "GGH", "GGS"],
	["SGGH", "GGCS", "CGGH", "HGGG"],
	["CGGHS", "SGGGC", "HGGSS"],
]
# Each entry is the raw attack of a shield guard at levels 1 through 26.
# The steeper late tiers account for the stat bonuses after level 14.
const GUARD_DAMAGE := [
	34,82,86,92,97,105,110,116,122,128,135,141,148,
	155,161,178,184,201,217,234,251,269,287,307,327,348
]


static func terrain(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"pos":SPAWN+Vector2(-180,-131), "kind":"tree", "radius":52.0},
		{"pos":SPAWN+Vector2(90,190), "kind":"rock", "radius":46.0},
		{"pos":SPAWN+Vector2(-530,-90), "kind":"rock", "radius":59.0},
		{"pos":SPAWN+Vector2(500,-165), "kind":"tree", "radius":51.0},
	]
	# Leave a clear path around every cluster. The player and a pursuing
	# group can always pass on either side, even at the map boundary.
	for i in 480:
		if result.size() >= 68: break
		var p := Vector2(rng.randf_range(165,WORLD_SIZE.x-165), rng.randf_range(165,WORLD_SIZE.y-165))
		if absf(p.x-SPAWN.x) < 610 and absf(p.y-SPAWN.y) < 375: continue
		if not spaced(p,result,286.0): continue
		result.append({"pos":p,"kind":"tree" if i%3 else "rock","radius":rng.randf_range(41,64)})
	return result


static func spaced(p: Vector2, others: Array, distance: float, key := "pos") -> bool:
	for other in others:
		if p.distance_squared_to(other[key]) < distance*distance: return false
	return true


static func scatter_opening(b, run_seed: int) -> void:
	# Move the three complete formations after map generation. Neither RNG
	# consumption nor rejection sampling for distant camps changes between runs.
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ 0xB147
	var outer: Array = b.squads.slice(OPENING.size())
	for i in OPENING.size():
		var area: Rect2 = CLEARINGS[i]
		var squad: Dictionary = b.squads[i]
		for attempt in 32:
			var p := SPAWN+area.position+Vector2(rng.randf(),rng.randf())*area.size
			if not spaced(p,b.obstacles,173.0) or not spaced(p,outer,317.0,"home"): continue
			var offset: Vector2 = p-squad.home
			squad.home = p
			squad.pos = p
			for u in squad.members:
				u.home += offset
				u.pos = u.home
				u.dir = u.pos.direction_to(SPAWN)
			break


static func location(b, rng: RandomNumberGenerator, boss: bool, old: Vector2) -> Vector2:
	# Favour scattered groups without blocking a replacement on a crowded map.
	# The last pass relaxes the spacing of homes, never walkability.
	for i in 400:
		# Leave room for an 88 px escort ring and the actor / HUD margin.
		var p := Vector2(rng.randf_range(145,WORLD_SIZE.x-145),rng.randf_range(180,WORLD_SIZE.y-180))
		var dist := p.distance_to(b.hero.pos)
		if boss:
			if dist < 620 or (i < 240 and dist > 1020): continue
		elif dist < (580 if old == Vector2.ZERO else 425): continue
		if old != Vector2.ZERO and old.distance_to(p) < 520: continue
		if not spaced(p,b.obstacles,173.0): continue
		var gap := 200.0 if i >= 220 else (285.0 if boss else 390.0)
		if spaced(p,b.squads,gap,"home") and spaced(p,b.squads,185.0): return p
	return Vector2.ZERO


static func level_for(b, rng: RandomNumberGenerator, boss: bool) -> int:
	if boss: return 5 + 3 * maxi(0, floori((b.clock+b.EPS)/b.BOSS_INTERVAL) - 1)
	# Reserve six random camps for elite patrols outside the opening clearing.
	if b.clock == 0.0 and b.squads.size() >= 6 and b.squads.size() % 6 == 0:
		return rng.randi_range(5,7)
	var baseline := 2 + floori(b.clock / 48.0)
	var catch_up := 0
	for group in b.squads:
		if not group.boss and absi(group.level - b.loadout.level) <= 1 and group.captain_id > 0:
			catch_up += 1
	if catch_up < 3 and baseline > b.loadout.level + 1:
		return maxi(1,b.loadout.level + rng.randi_range(-1,1))
	return maxi(1,baseline + rng.randi_range(-1,4))


static func tier_for(level: int, boss: bool) -> int:
	if boss: return 3
	return 0 if level < 4 else (1 if level < 9 else 2)


static func formation(squad: Dictionary, rng: RandomNumberGenerator) -> String:
	if squad.boss:
		if squad.level == 8 and not squad.fixed_camp: return "BGHC"
		return "BGHS" if squad.level < 10 else "BGGCHS"
	if squad.level == 1: return "GGG"
	var variants: Array = LAYOUTS[squad.tier]
	return variants[rng.randi_range(0,variants.size()-1)]


## Level one is the opening camp. The level-two guard hits for 82 raw:
## about 74 HP against a starting mage, 67 against a starting vanguard.
## Armour remains meaningful. Neither current player level nor elapsed time
## enters a spawned enemy's damage calculation.
static func guard_damage(level: int) -> float:
	var capped := clampi(level,1,GUARD_DAMAGE.size())
	return GUARD_DAMAGE[capped-1] + maxi(0,level-capped)*18.0


static func stats(kind: String, level: int, captain: bool) -> Dictionary:
	var boss := kind == "boss"
	var melee := boss or kind == "guard"
	var extra := level - 1
	var hp := (108.0 if melee else 86.0) + extra * 29.0
	var damage := guard_damage(level) * (1.0 if melee else 0.68)
	var power := 44.0 + extra * 9.0
	if captain:
		hp *= 1.7
		damage *= 1.32
		power *= 1.2
	if boss:
		hp = 1200.0 + extra * 170.0
		damage = guard_damage(level) * 1.18
		power = 105.0 + extra * 15.0
	return {
		"max_hp":hp, "hp":hp, "armor":(2.0 if melee else 0.0) + minf(extra,24) * 0.2,
		"range":77.0 if boss else (60.0 if melee else (195.0 if kind=="sniper" else 140.0)),
		"period":1.45 if boss else (1.8 if melee else 2.05), "dmg":damage, "spell_power":power,
		"speed":74.0 if boss else (67.0 if melee else 59.0), "melee":melee,
		"special":"rush" if kind=="guard" else Encounters.SPELLS[kind], "captor":false, "wait_for_shot":false,
		"grade":"boss" if boss else ("elite" if captain else ""),
		"name":Encounters.NAMES[kind] + ("队长" if captain and not boss else ""),
	}
