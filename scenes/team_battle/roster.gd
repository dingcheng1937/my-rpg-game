extends RefCounted
## Both sides and all previews read these combat-only snapshots. No progress writes.
const Loadout = preload("res://scenes/hunt/loadout.gd")
const Squads = preload("res://scenes/hunt/squads.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const Art = preload("res://scenes/auto_battle/roster.gd")
const HEROES := ["ranger","vanguard","mage"]
const TROOPS := ["guard","sniper","healer"]
const LEVELS := [1,2,6]
const DETAILS := {
	"mage":"魔法 · 火浪横扫同行前后排", "vanguard":"物理 · 近战斩击首个敌人",
	"ranger":"物理 · 箭矢贯穿同行前后排", "guard":"物理 · 冲锋使用普攻威力",
	"sniper":"物理 · 优先狙击同行前排", "healer":"治疗 · 救援低于 85% 血的队友"
}

static func make(kind: String, level := 1) -> Dictionary:
	var out: Dictionary
	if kind in HEROES:
		var def: Dictionary = Art.HEROES[kind]
		var run := Loadout.new()
		# Regular scenes/hunt/main.gd::new_run, including the ring left in the bag.
		run.start_build(def.index, 17)
		run.claim(36, 2)
		run.claim(18, 3)
		run.claim(48)
		var s: Dictionary = run.stats
		var id: int = run.slots[0]
		var skill: Dictionary = Book.ALL[id]
		var power: float = skill.power[0]
		if id == Book.ARROW: power += int(s.agility)
		out = {"hero":true, "name":def.name, "melee":run.melee, "level":run.level,
			"max_hp":s.max_hp, "max_mp":s.max_mp, "hp_regen":s.hp_regen, "regen":s.regen,
			"dmg":s.dmg, "agility":s.agility, "armor":s.armor, "resistance":s.resistance,
			"period":s.period, "skill":skill.name, "icon":skill.icon, "cost":skill.cost[0],
			"power":power, "cooldown":skill.cd[0], "gear":run.gear.duplicate()}
	elif kind in TROOPS:
		var s := Squads.stats(kind,level,false)
		var skill: Dictionary = Art.ENEMY_SKILLS[s.special]
		out = {"hero":false, "name":s.name, "melee":s.melee, "level":level,
			"max_hp":s.max_hp, "max_mp":0.0, "hp_regen":0.0, "regen":0.0,
			"dmg":s.dmg, "armor":s.armor, "resistance":s.get("resistance",0.0),
			"period":s.period, "skill":skill.name, "icon":skill.icon, "cost":0,
			"power":s.dmg if s.melee else s.spell_power, "cooldown":11.0}
	else:
		push_error("Unknown troop %s" % kind)
		return {}
	out.kind = kind
	out.desc = DETAILS[kind]
	out.hp = out.max_hp
	out.mp = out.max_mp
	return out

static func catalogue(level: int) -> Dictionary:
	var result := {}
	for k in HEROES+TROOPS: result[k] = make(k,level)
	return result

static func number(value: float) -> String:
	if absf(value) > 0 and absf(value) < 0.005: return "<0.01"
	return ("%.2f" % value).trim_suffix("0").trim_suffix("0").trim_suffix(".")
