extends RefCounted
## Runtime skill API. HeroData is generated from the editable hero records.
const HeroData = preload("res://scenes/frontline/hero_data.gd")
const SCALE := HeroData.SCALE
const LEVELS := HeroData.LEVELS
const HEROES := HeroData.HEROES
const WAVE_TRAVEL := HeroData.WAVE_TRAVEL
const WAVE_END := HeroData.WAVE_END
const SEAL_DELAY := HeroData.SEAL_DELAY
const SEAL_STUN := HeroData.SEAL_STUN
const BURN_TIME := HeroData.BURN_TIME
const BURN_MAX := HeroData.BURN_MAX
const BURN_SPEED := HeroData.BURN_SPEED
const STRIKE_DELAY := HeroData.STRIKE_DELAY
const SCEPTER_REACH := HeroData.SCEPTER_REACH
const SCEPTER_COST := HeroData.SCEPTER_COST
const MAGE := HeroData.MAGE
const RANGES := HeroData.RANGES
const CHARGE_LIMIT := HeroData.CHARGE_LIMIT
const CHARGE_DAMAGE := HeroData.CHARGE_DAMAGE
const CHARGE_ON_KILL := HeroData.CHARGE_ON_KILL
const CHARGE_ON_CREEP := HeroData.CHARGE_ON_CREEP
const CHARGE_DEATH_LOSS := HeroData.CHARGE_DEATH_LOSS
const AURA_RANGE := HeroData.AURA_RANGE
const AURA_REDUCTION := HeroData.AURA_REDUCTION
const NOVA_REACH := HeroData.NOVA_REACH
const NOVA_DURATION := HeroData.NOVA_DURATION
const NOVA_DEBUFF := HeroData.NOVA_DEBUFF
const NOVA_INNER := HeroData.NOVA_INNER
const NOVA_OUTER := HeroData.NOVA_OUTER
const NOVA_PER_BLADE := HeroData.NOVA_PER_BLADE
const NOVA_SLOW_TIME := HeroData.NOVA_SLOW_TIME
const NOVA_MOVE_FACTOR := HeroData.NOVA_MOVE_FACTOR
const NOVA_DAMAGE_FACTOR := HeroData.NOVA_DAMAGE_FACTOR
const GALE := HeroData.GALE
const PLUMES := HeroData.PLUMES
const SHRED := HeroData.SHRED
const HUNTER := HeroData.HUNTER
const TITLES := {"ninja_mage":"火女", "wind_hunter":"影魔"}
const NAMES := {
	"ninja_mage":["龙破斩","光击阵","炽魂","神灭斩"],
	"wind_hunter":["影压","支配死灵","魔王降临","魂之挽歌"],
}
const RAZES := ["近影压","中影压","远影压"]


static func opening_book(id: String) -> Array:
	# Never mutate the generated dictionaries shared with continuous play.
	var book := make_book(id).duplicate(true)
	for i in 4:
		book[i].name = RAZES[i] if id == "wind_hunter" and i < 3 else NAMES[id][i]
	if id == "wind_hunter":
		book[3].desc = "蓄力 1.67 秒，沿四周释放魂线。附近敌人减速 25%、普攻减半，持续 5 秒。"
	else:
		book[3].desc = "锁定敌人，出手后 0.25 秒命中。神杖增加射程，出手时直接造成纯粹伤害。"
	return book


static func opening_talent(u: Dictionary, group: int) -> Dictionary:
	if u.hero_id == "ninja_mage" or group == 3: return u.book[group]
	var row := talent(u,group).duplicate()
	row.name = NAMES[u.hero_id][group]
	if group == 1: row.desc = "正反补收 1 魂，击杀英雄收 12 魂。魂抵达后每个加 2 攻，死亡失去一半，向下取整。"
	if group == 2: row.desc = "900 范围内敌人减甲 3 / 4 / 5 / 6，离开后英雄保留 2 秒，普通单位保留 4 秒。"
	return row


static func opening_blades(souls: int, on_death := false) -> int:
	# A0CQ level 1 means +0 attack. Active Requiem reads the stored level
	# (souls + 1), whereas a death pulse reads the difference of two levels.
	return blade_count(souls if on_death else souls + 1, on_death)

static func blade_count(souls: int, on_death := false) -> int:
	var released := floori(souls * CHARGE_DEATH_LOSS) if on_death else souls
	return floori(float(released) / NOVA_PER_BLADE)

static func make_book(id: String) -> Array:
	if id == "ninja_mage": return MAGE
	var result := []
	for i in 3:
		var row := GALE.duplicate()
		row.merge(HUNTER[i],true)
		row.reach = RANGES[i]
		row.spell_id = HeroData.RAZE_IDS[i]
		row.desc = HeroData.GALE_DESCRIPTIONS[i]
		result.append(row)
	result.append(HUNTER[3])
	return result

static func talent(u: Dictionary, group: int) -> Dictionary:
	if u.hero_id == "ninja_mage": return MAGE[group]
	return [GALE,PLUMES,SHRED,HUNTER[3]][group]

static func next_level(u: Dictionary, group: int) -> int:
	if group < 0 or group > 3: return 0
	var levels: Array = LEVELS[1 if group == 3 else 0]
	return levels[u.ranks[group]] if u.ranks[group] < levels.size() else 0

static func rank(u: Dictionary, slot: int) -> int:
	return u.ranks[HeroData.SLOT_GROUPS[u.hero_id][slot]]

static func value(u: Dictionary, slot: int, key: String) -> float:
	return u.book[slot][key][maxi(rank(u,slot) - 1, 0)]
