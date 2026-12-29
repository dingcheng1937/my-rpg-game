extends RefCounted
## One lane, one hero per side. Wave 1 spawns at elapsed time 0.
## See docs/frontline/lanes-683d.md for the assumptions behind the data.

const Data = preload("res://scenes/frontline/lane_data.gd")
const WAVE_PERIOD: float = Data.WAVES.period
const START_GOLD: int = Data.INCOME.start_gold
const XP_RANGE: float = Data.EXPERIENCE.range
const BUYBACK_COOLDOWN: float = Data.BUYBACK.cooldown_seconds
const TOWER_TEAM_GOLD: int = Data.TOWER.team_gold
const TOWER_DENIED_GOLD: int = Data.TOWER.denied_gold
const MAX_LEVEL := Data.MAX_LEVEL


static func wave_counts(number: int) -> Dictionary:
	var elapsed := maxi(0, number - 1) * WAVE_PERIOD
	var melee: int = Data.WAVES.melee_start
	var ranged: int = Data.WAVES.ranged_start
	for threshold in Data.WAVES.melee_increase_seconds:
		if elapsed >= threshold: melee += 1
	for threshold in Data.WAVES.ranged_increase_seconds:
		if elapsed >= threshold: ranged += 1
	var siege := ranged if number > 0 and number % Data.WAVES.siege_every == 0 else 0
	return {"melee": melee, "ranged": ranged, "siege": siege}


## Deterministic mean damage. Keep inclusive bounty endpoints for the match RNG.
static func creep(kind: String, number: int) -> Dictionary:
	if not Data.CREEPS.has(kind): return {}
	var row: Dictionary = Data.CREEPS[kind]
	var elapsed := (number - 1) * WAVE_PERIOD
	var upgrades := clampi(floori(elapsed / Data.WAVES.upgrade_seconds), 0, Data.WAVES.max_upgrades)
	return {
		"hp": row.hp + row.hp_growth * upgrades, "damage": row.damage + row.damage_growth * upgrades,
		"reach": row.reach, "period": row.period, "armor": row.armor,
		"gold_min": row.gold_min, "gold_max": row.gold_max, "speed": Data.WAVES.speed, "xp": row.xp,
	}


## Physical type multiplier before numeric armor. Towers use the siege attack type.
static func attack_multiplier(source_kind: String, target_kind: String) -> float:
	var attack := "siege" if source_kind == "tower" else source_kind
	if not Data.ATTACK_MULTIPLIERS.has(attack): return 1.0
	var row: Dictionary = Data.ATTACK_MULTIPLIERS[attack]
	match target_kind:
		"melee", "ranged": return row.unarmored
		"hero": return row.hero
		"siege", "tower", "core": return row.fortified
	return 1.0


static func can_deny(hp: float, max_hp: float) -> bool:
	return hp > 0.0 and hp < max_hp * Data.EXPERIENCE.creep_deny_ratio


## The receiving hero's attack type matters, not the denied creep's attack type.
static func creep_xp(kind: String, denied: bool, melee_receiver := false) -> int:
	if not Data.CREEPS.has(kind): return 0
	if not denied: return Data.CREEPS[kind].xp
	return Data.EXPERIENCE.deny_melee_receiver if melee_receiver else Data.EXPERIENCE.deny_ranged_receiver


## XP between the current and the next level.
static func xp_needed(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL: return 0
	var total: Array = Data.EXPERIENCE.total_xp
	return total[level] - total[level - 1]


## Cumulative income. Subtract the previous reading, including across long frames.
static func passive_gold(seconds: float) -> int:
	# Tolerance compensates for accumulated frame-time error on exact tick boundaries.
	var ticks := maxi(0, floori(seconds / Data.INCOME.tick_seconds + 0.0000001))
	return ticks * Data.INCOME.gold_per_tick


## Single killer, no team net-worth or XP deficit. Streak belongs to the victim.
static func hero_gold(victim_level: int, first_blood := false, streak := 0, nearby := true) -> int:
	var level := clampi(victim_level, 1, MAX_LEVEL)
	var reward := Data.HERO_KILL
	var steps := maxi(0, mini(streak, reward.streak_max) - reward.streak_first + 1)
	var gold: int = reward.base_gold + reward.gold_per_level * level + reward.streak_gold_per_step * steps
	if first_blood: gold += reward.first_blood_gold
	if nearby: gold += reward.nearby_gold + reward.nearby_gold_per_level * level
	return gold


## The caller checks whether the survivor is inside XP_RANGE.
static func hero_xp(victim_level: int) -> int:
	var level := clampi(victim_level, 1, MAX_LEVEL)
	var reward := Data.HERO_KILL
	var base: int = reward.xp_per_level * level + reward.xp_offset
	if level <= reward.early_xp.size(): base = reward.early_xp[level - 1]
	return base + reward.nearby_xp_per_level * level


## Pass only the balance eligible for loss.
static func death_loss(level: int, gold: int) -> int:
	return mini(maxi(gold, 0), Data.DEATH.gold_loss_per_level * clampi(level, 1, MAX_LEVEL))


static func respawn_time(level: int) -> float:
	var current := clampi(level, 1, MAX_LEVEL)
	return float(floori(Data.DEATH.respawn_base_seconds + Data.DEATH.respawn_seconds_per_level * current))


## Select the next discrete shop slot, including when the raw price matches a slot exactly.
static func buyback_cost(level: int, seconds: float) -> int:
	var current := clampi(level, 1, MAX_LEVEL)
	var minutes := maxi(0, floori(seconds / 60.0))
	var cost := Data.BUYBACK
	var price: float = cost.base_gold + current * current * cost.gold_per_level_squared + minutes * cost.gold_per_minute
	return cost.price_step * mini(cost.price_steps, 1 + floori(price / cost.price_step))


static func buyback_penalty(seconds_left: float) -> float:
	return float(maxi(0, floori(seconds_left * Data.BUYBACK.respawn_penalty_ratio)))
