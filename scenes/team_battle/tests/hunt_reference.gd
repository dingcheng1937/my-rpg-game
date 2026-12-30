extends SceneTree
## Run with --path pointing at a regular Hunt checkout. No team mode imports here.
const Loadout = preload("res://scenes/hunt/loadout.gd")
const Hunt = preload("res://scenes/hunt/battle.gd")
const Squads = preload("res://scenes/hunt/squads.gd")
const Encounters = preload("res://scenes/arena_trial/encounters.gd")

func _initialize() -> void:
	var result := {}
	for index in 3:
		var run := Loadout.new()
		run.start_build(index, 17)
		run.claim(36, 2)
		run.claim(18, 3)
		run.claim(48)
		var hunt := Hunt.new(run, 17)
		var s: Dictionary = run.stats
		var kind: String = ["mage","vanguard","ranger"][index]
		result[kind] = {"max_hp":hunt.hero.hp, "max_mp":hunt.hero.mp, "dmg":s.dmg,
			"armor":s.armor, "period":s.period, "resistance":s.resistance, "agility":s.agility,
			"hp_regen":s.hp_regen, "regen":s.regen, "power":hunt.power(0), "cost":hunt.cost(0),
			"cooldown":hunt.delay(0), "skill":hunt.abilities()[0].name}
		var prior: float = hunt.hero.hp
		hunt._hurt(82.0, "盾卫普攻", false)
		result[kind].guard_hit = prior - hunt.hero.hp
	for kind in ["guard","sniper","healer"]:
		for level in [1,2,6]:
			var s := Squads.stats(kind,level,false)
			result[kind+str(level)] = {"max_hp":s.max_hp, "dmg":s.dmg, "armor":s.armor,
				"period":s.period, "power":s.dmg if s.melee else s.spell_power, "name":s.name}
	result.gap = Encounters.CAST_GAP
	print("HUNT_BASELINE=",JSON.stringify(result,"",true,true))
	quit()
