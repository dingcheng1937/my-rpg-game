extends RefCounted
## A roster selects profiles. A profile selects stats, attack distribution,
## visuals and starting actions. It never selects a different combat loop.
const Arena = preload("res://scenes/arena_trial/loadout.gd")
const B = preload("res://scenes/hunt/skill_book.gd")
const Rival = preload("res://scenes/frontline/rival.gd")
const OPEN = Arena.Lane.OPENING
const SHADOW := "wind_hunter"
const FIRE := "ninja_mage"
const MAGE := "ember_mage"
const GUARD := "oath_guard"
const RANGER := "scarlet_ranger"
const WOODS := [MAGE,GUARD,RANGER]
const HUNT := [SHADOW,FIRE,MAGE,GUARD,RANGER]
const ATTRIBUTES := {"str":"力量","agi":"敏捷","intel":"智力"}
const FIXED := {"dice":0,"sides":1}
# The woodland heroes use these cast points in both rosters. All other
# abilities take their own windup (including the full 0.67 s for each raze).
const WOODLAND_CASTS := {B.WAVE:0.28,B.SEAL:0.30,B.THUNDER:0.32}
const ALL := {
	SHADOW:{
		"name":"影魔","stats":Arena.Skills.HEROES[SHADOW],"roll":OPEN[SHADOW],
		"style":"opening","sprite":SHADOW,"bolt":"shadow","opening":B.RAZES,
		"groups":B.SHADOW_GROUPS,"offer":B.MAGE_GROUPS,"trial":B.SEAL,
		"clue":"三段影压","tip":"二级选光击阵替换 W，脱战后按 K 补回中影压。",
		"practice":"shadow",
		"pursuit":{"order":Rival.HUNTER_SKILLS,"slots":[B.RAZE,B.MIDDLE,B.FAR,B.NOVA,B.SOUL,B.AURA],
			"early":[62,73,42],"late":[136,73,59,61,58,31],
			"skills":"近、中、远影压","tip":"观察朝向，横移离开影压落点"}
	},
	FIRE:{
		"name":"火女","stats":Arena.Skills.HEROES[FIRE],"roll":OPEN[FIRE],
		"style":"opening","sprite":FIRE,"bolt":"fire","opening":[B.WAVE],
		"groups":B.MAGE_GROUPS,"offer":B.SHADOW_GROUPS,"trial":B.RAZE,
		"clue":"龙破斩","tip":"二级选影压，按 → 切中段，再按 W 装上。",
		"practice":"fire",
		"pursuit":{"order":Rival.MAGE_SKILLS,"slots":[B.WAVE,B.SEAL,-1,B.THUNDER,B.EMBERS,-1],
			"early":[31,74,59,62],"late":[30,74,59,136,61,58],
			"skills":"光击阵 / 龙破斩 / 神灭斩","tip":"见阵离圈，留魔免挡住后续法术"}
	},
	MAGE:{
		"name":"烬林术士","stats":Arena.BASE,"roll":FIXED,"casts":WOODLAND_CASTS,
		"overrides":{"attack_point":0.39,"backswing":0.08},
		"style":"mage","portrait":preload("res://Sprites/Actor/Characters/NinjaMageOrange/Faceset.png"),
		"opening":[B.WAVE],"groups":B.MAGE_GROUPS,"offer":B.SHADOW_GROUPS,"trial":B.RAZE,
		"clue":"炎潮  ·  瞄准一列敌人，释放收窄的火浪。","tip":"炎潮出手后再走位。二级可接中影压。",
		"practice":"fire","variants":B.MAGE_GROUPS
	},
	GUARD:{
		"name":"铁誓卫士","stats":Arena.FIGHTER,"roll":FIXED,"casts":WOODLAND_CASTS,
		"overrides":{"attack_point":0.30,"backswing":0.08},
		"style":"guard","portrait":preload("res://Sprites/Actor/Characters/KnightGold/Faceset.png"),
		"opening":[B.SLASH],"groups":[B.SLASH,B.LEAP,B.SIPHON,B.HAMMER],
		"offer":B.MAGE_GROUPS,"trial":B.SEAL,
		"clue":"弧光斩  ·  贴近敌人，挥剑横扫前方扇区。","tip":"先贴近再挥剑。二级可学光击阵留人。",
		"practice":"guard"
	},
	RANGER:{
		"name":"赤羽游侠","stats":B.Ranger.BASE,"roll":FIXED,"casts":WOODLAND_CASTS,
		"overrides":{"backswing":0.08},
		"style":"ranger","portrait":B.Ranger.PORTRAIT,"sound":"arrow",
		"opening":[B.ARROW],"groups":[B.ARROW,B.VAULT,B.VOLLEY,B.STAR],
		"offer":B.SHADOW_GROUPS,"trial":B.RAZE,
		"clue":"穿林箭  ·  穿透一排敌人，避开树石。","tip":"等箭离弦再移动。二级可学远影压。",
		"practice":"ranger"
	},
}

# Slots are active 1–4, then passive 1–2. Ranks are listed by learning
# group at the two practice levels, independent of the physical key.
const PRACTICE := {
	"shadow":{"slots":[B.RAZE,B.SEAL,B.FAR,B.MIDDLE,B.SOUL,B.EMBERS],
		"ranks":{B.RAZE:[3,4],B.SEAL:[2,3],B.SOUL:[1,1],B.EMBERS:[1,2]},"souls":6},
	"fire":{"slots":[B.WAVE,B.SEAL,B.MIDDLE,B.THUNDER,B.EMBERS,-1],
		"ranks":{B.WAVE:[3,4],B.SEAL:[1,2],B.RAZE:[2,2],B.EMBERS:[1,1],B.THUNDER:[0,1]}},
	"guard":{"slots":[B.SLASH,B.SEAL,B.LEAP,B.HAMMER,B.SIPHON,-1],
		"ranks":{B.SLASH:[3,4],B.SEAL:[1,2],B.LEAP:[1,1],B.HAMMER:[1,1],B.SIPHON:[1,2]}},
	"ranger":{"slots":[B.ARROW,B.SEAL,B.VAULT,B.STAR,B.VOLLEY,-1],
		"ranks":{B.ARROW:[3,4],B.SEAL:[1,2],B.VAULT:[1,1],B.STAR:[1,1],B.VOLLEY:[1,2]}}
}
const PURSUERS := [SHADOW,FIRE]


static func stats(profile: Dictionary) -> Dictionary:
	var data: Dictionary = profile.stats.duplicate()
	var roll: Dictionary = profile.roll
	if roll.has("base"):
		data.dmg = roll.base + roll.dice*(roll.sides+1)*0.5
	if roll.has("hp_regen"): data.hp_regen = roll.hp_regen
	data.merge(profile.get("overrides",{}),true)
	return data
