extends RefCounted
## One plan drives the scouting report, spawns, telegraphs and item carriers.
## A letter is a role; the order of non-guards is the opening cast sequence.
const Lane = preload("res://scenes/frontline/lane_data.gd")
const Skills = preload("res://scenes/frontline/abilities.gd")
const ROLE := {"G":"guard", "H":"healer", "S":"sniper", "C":"caster", "B":"boss"}
const NAMES := {
	"guard":"盾卫", "healer":"治疗者", "sniper":"狙击手", "caster":"咒术师", "boss":"首领"
}
const SPELLS := {"guard":"", "healer":"heal", "sniper":"snipe", "caster":"curse", "boss":"slam"}
const WARNINGS := {"heal":"治疗", "snipe":"物理狙击", "curse":"魔法爆发", "slam":"重击"}
const FORMATIONS := [
	["盾后援手", "GHGG", "盾卫已负伤，先集火治疗者，阻止回血。"],
	["交叉救援", "GHHG", "两名治疗者互相照应，集中火力逐一击破。"],
	["精英护卫", "GGHG", "精英盾卫生命更高，先解决治疗者。"],
	["狙击阵地", "SGGG", "看准射线，出手前躲到柱后。魔免无效。"],
	["破阵先锋", "BGHG", "打断首领重击，或在落锤前离开红圈。"],
	["咒焰初现", "CGGGG", "石柱挡不住咒术，留 W 打断或提前开魔免。"],
	["远程夹击", "SHGGG", "借柱避开狙击，找机会击杀治疗者。"],
	["祭坛争夺", "GHCGG", "进圈暂停夺点。控制或击败夺点者。"],
	["双线伏击", "SGCGG", "先挡枪再打断咒术，避免两头受击。"],
	["铁幕围城", "SBGHG", "狙击先手，留意脚下重击，绕柱后回圈。"],
	["接力施咒", "CHCGGG", "先打断第一轮，集火另一名咒术师。"],
	["烽火夹道", "GSSHGG", "两次瞄准来自不同方向，优先清掉一个。"],
	["三方争夺", "GSCGGG", "借右柱挡枪，回圈后打断咒术或开魔免。"],
	["护阵法师", "HCGSGG", "夺点时优先解决援护，再集中火力破阵。"],
	["烬林决战", "GSBCHGG", "借柱避枪，保留控制或魔免应对全场咒术。"]
]
const ENDLESS := [
	["GSHGGG", "GCHGGG", "SGCGGG", "HGSCGG", "SBGCHGG"],
	["CHGGGG", "SHCGGG", "GHCSGG", "CGHSGGG", "GCBHSGG"],
	["SGCHGGG", "HGCSSGG", "CGHSCGG", "SGCHCGG", "GHSBCGG"]
]
const FIRST_CAST := 1.0
const CAST_GAP := 3.2
const CAST_TIME := 2.5
const SPAWNS := {
	"guard":[Vector2(607,238), Vector2(840,465), Vector2(486,474), Vector2(839,230)],
	"healer":[Vector2(710,202), Vector2(553,211)],
	"sniper":[Vector2(905,196), Vector2(377,478)],
	"caster":[Vector2(530,245), Vector2(760,270)],
	"boss":[Vector2(752,285)]
}

static func build(wave: int, rng: RandomNumberGenerator) -> Dictionary:
	var set_no := floori(float(wave - 1) / 5.0)
	var stage := (wave - 1) % 5
	var endless := wave > 15
	var altar := wave in [8, 10, 12, 13, 14, 15] or (endless and (stage >= 2 or set_no >= 5))
	var line: Array = FORMATIONS[mini(wave, 15)-1]
	var title: String = line[0]
	var roles: String = line[1]
	var hint: String = line[2]
	if endless:
		title = "无尽 · 第 %d 组" % (set_no-2)
		roles = ENDLESS[mini(2, set_no-3)][stage]
		# Keep the last pattern varied after the main groups have been exhausted.
		if set_no >= 6 and set_no % 2 == 0: roles = roles.reverse()
		hint = "先看读条次序，打断最危险的一招。"
		if altar: hint = "注意进圈阻止夺点，先解决最危险的后排。"
	var order := PackedStringArray()
	var units: Array[Dictionary] = []
	var slots := {}
	var ordinary: Array[int] = []
	for code in roles:
		var kind: String = ROLE[code]
		var slot: int = slots.get(kind,0)
		slots[kind] = slot + 1
		var pos: Vector2 = SPAWNS[kind][slot]
		if wave <= 3 and kind=="guard" and slot==1: pos = Vector2(949,480)
		if endless and set_no % 2 == 1: pos.y = 674 - pos.y
		if endless and set_no % 3 == 1: pos.x = 1280 - pos.x
		var grade := ""
		if kind == "boss": grade = "boss"
		elif stage == 2 and units.is_empty(): grade = "elite"
		else: ordinary.append(units.size())
		var special: String = SPELLS[kind]
		var unit := _stats(kind,grade,wave)
		# Intro guards arrive hurt. Stopping the heal is immediately valuable.
		unit.hp = unit.max_hp * 0.4 if wave==1 and kind=="guard" else float(unit.max_hp)
		unit.merge({
			"id":units.size()+1, "kind":kind, "name":NAMES[kind], "grade":grade,
			"pos":pos, "captor":altar and kind=="guard" and slot==0,
			"special":special, "next_cast":FIRST_CAST+order.size()*CAST_GAP,
		})
		units.append(unit)
		if special != "": order.append(WARNINGS[special])
	units[ordinary[rng.randi_range(0, ordinary.size()-1)]].grade = "basic"
	return {"name":title, "hint":hint, "altar":altar, "elite":stage==2,
		"boss":stage==4, "order":" → ".join(order), "units":units,
		"opener_end":FIRST_CAST+order.size()*CAST_GAP}

static func _stats(kind: String, grade: String, wave: int) -> Dictionary:
	# Arena-specific budgets. More guards share the damage of each wave.
	# Keep the lane armour and attack ranges, but let an unbooted mage kite.
	var base := "melee" if kind in ["guard","boss"] else "ranged"
	var row: Dictionary = Lane.CREEPS[base]
	var upgrades := mini(Lane.WAVES.max_upgrades, floori((wave - 1) / 2.0))
	var health := (245 if base == "melee" else 210) + upgrades * 16
	# Back-line hits count individually, but leave a longer opening to reposition.
	var strength := 8.5 + upgrades * 0.9 if base == "melee" else 13.0 + upgrades * 1.2
	var speed := 220.0 if base == "melee" else 195.0
	if grade == "elite":
		health *= 2
		strength *= 1.25
	var spell_power := 0.0
	match kind:
		"sniper": spell_power = 70.0 + upgrades * 12.0
		"healer": spell_power = 65.0 + upgrades * 9.0
		"caster": spell_power = 95.0 + upgrades * 14.0
		"boss":
			health = 580 + upgrades * 135
			strength *= 1.8
			speed = 190.0
			spell_power = 105.0 + upgrades * 14.0
	return {
		"max_hp":health,
		"armor":row.armor, "period":row.period if base == "melee" else 1.6,
		"range":row.reach*Skills.SCALE + (41.0 if kind=="boss" else (29.0 if base=="melee" else 0.0)),
		"speed":speed * Skills.SCALE,
		"dmg":strength,
		"spell_power":spell_power, "melee":base=="melee"
	}
