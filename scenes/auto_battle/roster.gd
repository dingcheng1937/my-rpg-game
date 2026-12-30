extends RefCounted
## Build fresh, combat-only snapshots. No changes to Hunt's stats, gear or skills.
const Loadout = preload("res://scenes/hunt/loadout.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const Squads = preload("res://scenes/hunt/squads.gd")

const HEROES := {
	"mage": {"index": 0, "name": "烬林术士", "skill": Book.WAVE, "desc": "火焰攻击单个敌人"},
	"vanguard": {"index": 1, "name": "铁誓卫士", "skill": Book.SLASH, "desc": "挥剑重斩单个敌人"},
	"ranger": {"index": 2, "name": "赤羽游侠", "skill": Book.ARROW, "desc": "穿透同一行的前后排"},
}
const ENEMY_SKILLS := {
	"rush": {"name": "冲锋", "desc": "冲击单个敌人",
		"icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")},
	"heal": {"name": "治疗", "desc": "治疗生命比例最低的友方",
		"icon": preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png")},
	"snipe": {"name": "狙击", "desc": "瞄准单个敌人，前排优先",
		"icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png")},
}


static func make(kind: String) -> Dictionary:
	var unit: Dictionary
	if HEROES.has(kind):
		unit = _hero(HEROES[kind])
	elif kind in ["guard", "healer", "sniper"]:
		unit = _enemy(kind)
	else:
		push_error("未知的沙盒单位：%s" % kind)
		return {}
	unit.kind = kind
	unit.hp = unit.max_hp
	unit.mp = unit.max_mp
	return unit


static func _hero(definition: Dictionary) -> Dictionary:
	var loadout := Loadout.new()
	loadout.set_hero(definition.index)
	var stats: Dictionary = loadout.stats
	var skill: Dictionary = Book.ALL[definition.skill]
	# Use level-one, unequipped stats and rank-one base skill power.
	# Shorten hero health pools to match a small squad instead of a solo run.
	return {
		"name": definition.name, "melee": loadout.melee,
		"max_hp": roundi(stats.max_hp * 0.72), "max_mp": roundi(stats.max_mp),
		"dmg": roundi(stats.dmg), "armor": stats.armor, "period": stats.period,
		"skill": skill.name, "desc": definition.desc, "icon": skill.icon,
		"cost": skill.cost[0], "power": skill.power[0], "cooldown": skill.cd[0],
	}


static func _enemy(kind: String) -> Dictionary:
	var stats := Squads.stats(kind, 6, false)
	var skill: Dictionary = ENEMY_SKILLS[stats.special]
	# Level-six guards set the frontline benchmark at about 500 HP / 60 damage.
	# Rush uses the original attack. Ranged spells scale from Hunt's spell power.
	var power := roundi(stats.dmg)
	if not stats.melee:
		power = roundi(stats.spell_power * (1.25 if kind == "healer" else 1.4))
	return {
		"name": stats.name, "melee": stats.melee,
		"max_hp": roundi(stats.max_hp * (2.0 if stats.melee else 1.5)), "max_mp": 0,
		"dmg": roundi(stats.dmg * 4.0 / 7.0), "armor": stats.armor, "period": stats.period,
		"skill": skill.name, "desc": skill.desc, "icon": skill.icon,
		# Hunt normal enemies use an 11-second ability interval (hunt/enemy_ai.gd).
		"cost": 0, "power": power, "cooldown": 11.0,
	}
