extends RefCounted
## Generated from data/dota/game/lane.json by python tools/dota/lane.py --write.
## Edit the JSON source and regenerate.

const MAX_LEVEL := 25
const WAVES := {
	"period": 30.0,
	"melee_start": 3,
	"ranged_start": 1,
	"melee_increase_seconds": [
		999,
		1999,
		2999
	],
	"ranged_increase_seconds": [
		2699
	],
	"siege_every": 7,
	"upgrade_seconds": 450.0,
	"max_upgrades": 30,
	"speed": 325.0
}
const CREEPS := {
	"melee": {
		"hp": 550,
		"damage": 21.0,
		"reach": 100.0,
		"period": 1.0,
		"armor": 2.0,
		"gold_min": 38,
		"gold_max": 48,
		"xp": 62,
		"hp_growth": 10,
		"damage_growth": 1.0
	},
	"ranged": {
		"hp": 300,
		"damage": 23.5,
		"reach": 500.0,
		"period": 1.0,
		"armor": 0.0,
		"gold_min": 43,
		"gold_max": 53,
		"xp": 41,
		"hp_growth": 10,
		"damage_growth": 2.0
	},
	"siege": {
		"hp": 550,
		"damage": 40.5,
		"reach": 690.0,
		"period": 2.7,
		"armor": 0.0,
		"gold_min": 66,
		"gold_max": 80,
		"xp": 88,
		"hp_growth": 0,
		"damage_growth": 0.0
	}
}
const ATTACK_MULTIPLIERS := {
	"hero": {
		"unarmored": 1.0,
		"hero": 1.0,
		"fortified": 0.5
	},
	"melee": {
		"unarmored": 1.0,
		"hero": 0.75,
		"fortified": 0.7
	},
	"ranged": {
		"unarmored": 1.5,
		"hero": 0.5,
		"fortified": 0.35
	},
	"siege": {
		"unarmored": 1.0,
		"hero": 0.75,
		"fortified": 1.5
	}
}
const EXPERIENCE := {
	"range": 1325.0,
	"total_xp": [
		0,
		200,
		500,
		900,
		1400,
		2000,
		2600,
		3200,
		4400,
		5400,
		6000,
		8200,
		9000,
		10400,
		11900,
		13500,
		15200,
		17000,
		18900,
		20900,
		23000,
		25200,
		27500,
		29900,
		32400
	],
	"creep_deny_ratio": 0.5,
	"deny_melee_receiver": 31,
	"deny_ranged_receiver": 20
}
const INCOME := {
	"start_gold": 625,
	"tick_seconds": 0.6,
	"gold_per_tick": 1
}
const HERO_KILL := {
	"base_gold": 200,
	"gold_per_level": 9,
	"first_blood_gold": 150,
	"nearby_gold": 40,
	"nearby_gold_per_level": 7,
	"streak_first": 3,
	"streak_max": 10,
	"streak_gold_per_step": 60,
	"early_xp": [
		100,
		120,
		160,
		220
	],
	"xp_per_level": 100,
	"xp_offset": -200,
	"nearby_xp_per_level": 20
}
const DEATH := {
	"gold_loss_per_level": 30,
	"respawn_base_seconds": 5.0,
	"respawn_seconds_per_level": 3.8
}
const BUYBACK := {
	"cooldown_seconds": 420.0,
	"base_gold": 100.0,
	"gold_per_level_squared": 1.5,
	"gold_per_minute": 15,
	"price_step": 50,
	"price_steps": 60,
	"respawn_penalty_ratio": 0.25
}
const TOWER := {
	"hp": 1300,
	"damage": 110,
	"reach": 700,
	"period": 1.0,
	"armor": 20.0,
	"deny_ratio": 0.1,
	"team_gold": 160,
	"denied_gold": 80,
	"last_hit_base": 148,
	"last_hit_dice": 2,
	"last_hit_sides": 51
}
const CORE := {
	"hp": 2300,
	"damage": 72,
	"reach_px": 206,
	"period": 1.05
}
const CAMPS := {
	"slime": {
		"hp": 185,
		"damage": 17,
		"speed_px": 52,
		"reach_px": 105,
		"period": 1.7,
		"gold": 42,
		"xp": 45,
		"respawn_seconds": 35.0
	},
	"eye": {
		"hp": 710,
		"damage": 52,
		"speed_px": 72,
		"reach_px": 64,
		"period": 1.3,
		"gold": 45,
		"xp": 65,
		"respawn_seconds": 55.0
	}
}
const OPENING := {
	"seed": 683,
	"day_seconds": 240.0,
	"hero_day": 1800.0,
	"hero_night": 800.0,
	"creep_day": 850.0,
	"creep_night": 800.0,
	"armor_per_agi": 0.14,
	"soul_speed": 500.0,
	"soul_tick": 0.03,
	"aura_hero": 2.0,
	"aura_unit": 4.0,
	"guard_distance": 600.0,
	"return_time": 3.0,
	"aggro_range": 500.0,
	"aggro_seconds": 2.0,
	"aggro_cd": 2.5,
	"ninja_mage": {
		"dice": 2,
		"sides": 10,
		"base": 11,
		"attack_back": 0.78,
		"hp_regen": 0.25
	},
	"wind_hunter": {
		"dice": 2,
		"sides": 4,
		"base": 13,
		"attack_back": 0.54,
		"hp_regen": 0.25
	},
	"melee": {
		"dice": 1,
		"sides": 5,
		"base": 18,
		"attack_back": 0.533,
		"point": 0.467,
		"missile": 0.0,
		"hp_regen": 0.5,
		"mp": 0
	},
	"ranged": {
		"dice": 1,
		"sides": 6,
		"base": 20,
		"attack_back": 0.67,
		"point": 0.5,
		"missile": 900.0,
		"hp_regen": 2.0,
		"mp": 500,
		"unec_point": 0.53,
		"unec_back": 0.47
	},
	"outrunner": {
		"dice": 1,
		"sides": 4,
		"base": 17,
		"attack_back": 0.3,
		"point": 0.5,
		"level": 2,
		"hp": 550,
		"mp": 0,
		"hp_regen": 0.5,
		"armor": 2.0,
		"speed": 350.0,
		"reach": 100.0,
		"acquire": 300.0,
		"period": 1.3,
		"gold": 18,
		"gold_dice": 2,
		"gold_sides": 3,
		"xp": 41
	},
	"khan": {
		"dice": 1,
		"sides": 7,
		"base": 48,
		"attack_back": 0.3,
		"point": 0.3,
		"level": 5,
		"hp": 1100,
		"mp": 200,
		"hp_regen": 1.0,
		"armor": 4.0,
		"speed": 320.0,
		"reach": 100.0,
		"acquire": 300.0,
		"period": 1.5,
		"gold": 60,
		"gold_dice": 6,
		"gold_sides": 3,
		"xp": 119
	},
	"stomp": {
		"radius": 250.0,
		"windup": 0.5,
		"damage": 25.0,
		"hero_stun": 2.0,
		"unit_stun": 3.0,
		"cost": 100.0,
		"cooldown": 20.0
	}
}
const FIELD := {
	"recall_seconds": 3.0,
	"camp_range_px": 155.0,
	"melee_reach_px": 34.0,
	"base_range_px": 100.0,
	"base_hp_rate": 0.24,
	"base_mp_rate": 0.28
}
