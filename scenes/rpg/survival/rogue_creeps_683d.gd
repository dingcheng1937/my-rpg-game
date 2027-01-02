extends RefCounted
## Authentic DOTA 1 (6.83d) neutral creep stats, hero camp defender builds,
## and three-hero pursuit calibration for the Axe Squad preset.
## Values match data/dota/reference/6.83d/{units,abilities}.json and lane_data.gd.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const ForgeData = preload("res://scenes/frontline/forge_data.gd")
const Encounters = preload("res://scenes/hunt/classic/encounters.gd")

const CREEPS := {
	"kobold_leader": {
		"name": "狗头人长官", "hp": 400.0, "dmg": 11.5, "armor": 0.0, "resist": 0.0,
		"reach": 100.0, "speed": 330.0, "bat": 1.35, "immune": false, "aura": "speed",
	},
	"troll_priest": {
		"name": "森林巨魔牧师", "hp": 450.0, "dmg": 23.0, "armor": 0.0, "resist": 0.0,
		"reach": 600.0, "speed": 290.0, "bat": 1.5, "immune": false,
		"spell": "heal", "cd": 4.0, "windup": 0.6, "spell_power": 120.0,
	},
	"centaur_courser": {
		"name": "半人马先行者", "hp": 550.0, "dmg": 19.5, "armor": 2.0, "resist": 0.0,
		"reach": 100.0, "speed": 350.0, "bat": 1.3, "immune": false,
	},
	"centaur_khan": {
		"name": "半人马可汗", "hp": 1100.0, "dmg": 52.0, "armor": 4.0, "resist": 0.0,
		"reach": 100.0, "speed": 320.0, "bat": 1.5, "immune": false,
		"spell": "stomp", "cd": 20.0, "windup": 0.5, "spell_power": 25.0, "stun": 2.0,
	},
	"hellbear": {
		"name": "地狱熊怪", "hp": 950.0, "dmg": 51.5, "armor": 4.0, "resist": 0.0,
		"reach": 100.0, "speed": 320.0, "bat": 1.55, "immune": false,
		"spell": "clap", "cd": 12.0, "windup": 0.55, "spell_power": 150.0,
	},
	"satyr_tormenter": {
		"name": "萨特苦难使者", "hp": 1100.0, "dmg": 52.0, "armor": 0.0, "resist": 0.0,
		"reach": 300.0, "speed": 290.0, "bat": 1.35, "immune": false, "aura": "regen",
		"spell": "shockwave", "cd": 8.0, "windup": 0.5, "spell_power": 125.0,
	},
	"wildkin": {
		"name": "枭兽撕裂者", "hp": 950.0, "dmg": 53.0, "armor": 4.0, "resist": 0.0,
		"reach": 128.0, "speed": 320.0, "bat": 1.35, "immune": false, "aura": "armor",
	},
	"black_dragon": {
		"name": "远古黑龙", "hp": 2000.0, "dmg": 47.0, "armor": 4.0, "resist": 0.0,
		"reach": 300.0, "speed": 300.0, "bat": 1.5, "immune": true, "aura": "dragon_armor",
		"spell": "fireball", "cd": 9.0, "windup": 0.7, "spell_power": 150.0,
	},
	"granite_golem": {
		"name": "远古花岗岩傀儡", "hp": 2000.0, "dmg": 82.0, "armor": 8.0, "resist": 0.0,
		"reach": 128.0, "speed": 270.0, "bat": 1.35, "immune": true, "aura": "granite",
	},
}

const HERO_SPELLS := {"U00K": "burrow", "Hjai": "freezing", "Ewar": "ambush", "Ofar": "ravage"}

# Real 6.83d item IDs from ForgeData.ITEMS worn by hero camp guards per map tier (0..3).
const HERO_GEAR := {
	"U00K": [[78, 24], [78, 62, 42], [78, 59, 62, 58], [78, 163, 136, 58]],
	"Hjai": [[78, 26], [78, 62, 58], [78, 31, 62, 58, 42], [78, 30, 136, 59, 58]],
	"Ewar": [[77, 25], [77, 147, 42], [77, 147, 110, 58], [77, 110, 136, 154, 58]],
	"Ofar": [[78, 42], [78, 62, 42, 58], [78, 59, 62, 160], [78, 163, 136, 160]],
}

# Real 6.83d gear sets for rogue-mode pursuit captains (3-hero squad anchor).
const PURSUER_GEAR := {
	"wind_hunter": {
		1: [73, 62, 42, 24],
		2: [73, 62, 59, 58, 89, 31],
	},
	"ninja_mage": {
		1: [74, 31, 62, 42, 58],
		2: [74, 31, 59, 62, 58],
	},
}


static func pursuer_level(count: int, turn: int) -> int:
	var base_lv: int = (8 + 4 * (turn - 1)) if count >= 3 else (5 + 3 * (turn - 1) if count == 1 else 7 + 3 * (turn - 1))
	return clampi(base_lv, 5, 25)


static func _ult_rank(level: int) -> int:
	return 3 if level >= 16 else (2 if level >= 11 else 1)


static func _basic_rank(level: int) -> int:
	return 4 if level >= 7 else (3 if level >= 5 else (2 if level >= 3 else 1))


static func hero_record(code: String, level: int, tier: int) -> Dictionary:
	var lv := clampi(level, 1, 25)
	var source: Dictionary = R.Roster.HEROES[code]
	var s: Dictionary = source.stats
	var str_v: float = s.ustr + s.ustp * (lv - 1)
	var agi_v: float = s.uagi + s.uagp * (lv - 1)
	var int_v: float = s.uint + s.uinp * (lv - 1)
	var hp_bonus := 0.0
	var dmg_bonus := 0.0
	var armor_bonus := 0.0
	var ias_bonus := 0.0
	var speed_bonus := 0.0
	var hp_regen := float(s.uhpr)
	var resist := 0.25
	var gear_list: Array = HERO_GEAR[code][clampi(tier, 0, HERO_GEAR[code].size() - 1)]
	for item_id in gear_list:
		var mods: Dictionary = ForgeData.ITEMS[item_id].mods
		str_v += mods.get("str", 0.0)
		agi_v += mods.get("agi", 0.0)
		int_v += mods.get("intel", 0.0)
		hp_bonus += mods.get("hp", 0.0)
		dmg_bonus += mods.get("dmg", 0.0)
		armor_bonus += mods.get("armor", 0.0)
		ias_bonus += mods.get("ias", 0.0)
		speed_bonus += mods.get("speed", 0.0)
		hp_regen += mods.get("hp_regen", 0.0)
		var mr: float = mods.get("magic_resist", 0.0)
		if mr > 0.0: resist = 1.0 - (1.0 - resist) * (1.0 - mr)
	var primary: float = {"力量": str_v, "敏捷": agi_v, "智力": int_v}[source.attribute]
	var hp: float = roundf(s.uhpm + 19.0 * str_v + hp_bonus)
	var armor: float = (s.udef - 1.0) + 0.14 * agi_v + armor_bonus
	var dmg: float = s.ua1b + s.ua1d * (s.ua1s + 1) * 0.5 + primary + dmg_bonus
	var ias: float = clampf(100.0 + agi_v + ias_bonus, 20.0, 600.0)
	var period: float = s.ua1c / (ias / 100.0)
	var spell: String = HERO_SPELLS[code]
	var spell_power := 180.0
	var stun := 0.0
	var cd := 12.0
	var windup := 0.8
	var crit := 1.0
	match code:
		"U00K":
			spell_power = [100.0, 160.0, 220.0, 280.0][_basic_rank(lv) - 1]
			stun = 2.17
			cd = 11.0
			windup = 0.65
		"Hjai":
			spell_power = [105.0, 170.0, 250.0][_ult_rank(lv) - 1]
			cd = 14.0
			windup = 0.85
		"Ewar":
			crit = [2.3, 3.4, 4.5][_ult_rank(lv) - 1]
			spell_power = dmg * crit
			cd = 8.5
			windup = 0.65
		"Ofar":
			var ur := _ult_rank(lv) - 1
			spell_power = [200.0, 290.0, 380.0][ur]
			stun = [2.02, 2.32, 2.77][ur]
			cd = 16.0
			windup = 0.85
	return {
		"name": source.name, "hp": hp, "dmg": dmg, "armor": armor, "resist": resist,
		"reach": float(s.ua1r), "speed": minf(522.0, float(s.umvs) + speed_bonus),
		"bat": period, "hp_regen": hp_regen + 0.03 * str_v, "immune": false,
		"spell": spell, "spell_power": spell_power, "stun": stun, "cd": cd, "windup": windup,
		"crit": crit, "gear": gear_list.duplicate(),
	}


static func tune_pursuer(b, group: Dictionary, lead: Dictionary) -> void:
	## Keep 100% authentic 6.83d hero stats, skill trees and real items, while
	## matching level, Necromastery souls and gear tier to a 3-hero squad.
	var count: int = b.roster.size()
	var turn: int = b.hunts
	var run = lead.build
	var target_lv: int = pursuer_level(count, turn)
	run.level = target_lv
	run.xp = run.Lane.EXPERIENCE.total_xp[target_lv - 1]
	var setup: Dictionary = run.profile.pursuit
	var plan: Array = setup.order
	var groups: Array = run.profile.groups
	run.known.clear()
	for i in mini(plan.size(), mini(target_lv, 14) + (1 if target_lv >= 16 else 0)):
		var key: int = groups[plan[i]]
		run.known[key] = run.known.get(key, 0) + 1
	Encounters.equip_plan(run, setup.slots)
	# Replace gear cleanly with the wave-appropriate 6.83d item set.
	for i in run.gear.size():
		run._put(i, {})
	var by_hero: Dictionary = PURSUER_GEAR.get(run.hero_id, {})
	var equipment: Array = setup.late if turn >= 3 else by_hero.get(turn, setup.early)
	if count == 1 and turn < 3: equipment = setup.early
	for i in equipment.size(): run.claim(equipment[i], i)
	# Authentic 6.83d Necromastery souls for Shadow Fiend so his right-click
	# and Requiem of Souls reflect a real mid/late-game SF.
	if run.hero_id == "wind_hunter":
		var soul_rank: int = run.skill_rank(Encounters.Book.SOUL)
		var cap: int = [0, 15, 22, 29, 36][clampi(soul_rank, 0, 4)]
		var farmed: int = (12 + 6 * (turn - 1)) if count >= 3 else (6 + 6 * (turn - 1))
		run.souls = mini(cap, farmed)
		run._rebuild()
	lead.level = run.level
	lead.hero_item = equipment[0]
	lead.max_hp = run.stats.max_hp
	lead.max_mp = run.stats.max_mp
	lead.hp = lead.max_hp
	lead.mp = lead.max_mp
	group.level = maxi(group.level, run.level)
	Encounters._sync_pursuer(lead)
	lead.record.level = lead.level
	lead.record.gear = equipment.duplicate()
	lead.record.hp = lead.max_hp
