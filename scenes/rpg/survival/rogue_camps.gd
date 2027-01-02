extends RefCounted
## One-off trail, authentic DOTA 1 (6.83d) camps and post-pursuer full-map
## tier refreshes. Three-hero squad uses 100% original 6.83d creep/hero stats.
const Creeps683d = preload("res://scenes/rpg/survival/rogue_creeps_683d.gd")
const Data = Creeps683d
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const Groups = preload("res://scenes/hunt/squads.gd")
const START := Groups.SPAWN
const ROUTE := [Vector2(290,-88),Vector2(232,-490),Vector2(-170,-580),Vector2(-586,-420),Vector2(-765,0)]
const REWARDS := [230,270,400,500,600]
const COURSER := "centaur_courser"
const PRIEST := "troll_priest"
const KOBOLD := "kobold_leader"
const BEAR := "hellbear"
const SATYR := "satyr_tormenter"
const KHAN := "centaur_khan"
const OWL := "wildkin"
const ANCIENTS := ["black_dragon","granite_golem"]
const TRAIL := [["G","G","G"],["G","G","S"],["G","G","H"],[KOBOLD,COURSER,COURSER],[BEAR,COURSER]]
const COMMON := [[PRIEST,COURSER,COURSER],[BEAR,KOBOLD],[KHAN,COURSER]]
const ADVANCED := [[SATYR,OWL],["U00K",COURSER],["Hjai",COURSER]]
const HIGH := [["Ewar",PRIEST],["Ofar",PRIEST],[SATYR,OWL,KHAN]]
# Post-pursuer tier pools: zero low-level camps after defeating a pursuer wave.
const TIER1_CAMPS := [
	[KHAN,COURSER,PRIEST],[BEAR,BEAR],[SATYR,OWL],
	["U00K",COURSER,PRIEST],["Hjai",COURSER,PRIEST],[SATYR,OWL,KHAN],
]
const TIER2_CAMPS := [
	[SATYR,OWL,KHAN],[BEAR,KHAN,PRIEST],["Ewar",PRIEST,COURSER],
	["Ofar",PRIEST,KHAN],["U00K",SATYR,PRIEST],["Hjai",BEAR,PRIEST],
]
const TIER3_CAMPS := [
	["Ofar",SATYR,PRIEST],["Ewar",KHAN,PRIEST],["U00K",BEAR,OWL],
	["Hjai",SATYR,KHAN],[SATYR,OWL,KHAN,PRIEST],
]
const ESCORTS := [
	[COURSER,COURSER,PRIEST],[SATYR,KOBOLD,KHAN],
	[BEAR,KHAN,KOBOLD,COURSER,COURSER],[PRIEST,OWL,BEAR,COURSER,COURSER],
	[SATYR,OWL,KOBOLD,SATYR,COURSER],
]
const HERO_SPELLS := Creeps683d.HERO_SPELLS
const HINTS := {
	COURSER:"会追击靠近本营的单位。让前排拦住它。",
	KOBOLD:"加速光环提高同营 12% 移速。先击杀它再拉开距离。",
	PRIEST:"治疗受伤的同伴。沉默、眩晕或集火可以打断。",
	BEAR:"雷霆一击造成 150 魔法伤害并减速。退到预警圈外。",
	KHAN:"战争践踏眩晕附近单位 2 秒。先分散，或打断蓄力。",
	SATYR:"冲击波造成 125 魔法伤害，自带 4/秒回血光环。横向移动避开。",
	OWL:"坚韧光环为同营提供 +3 护甲。普攻队优先击杀。",
	"black_dragon":"魔免，自带 +2 护甲光环。离开火球落点，用普攻或召唤物击杀，也可绕行。",
	"granite_golem":"魔免，自带 +15% 最大生命光环。高护甲近战，适合拉开距离持续射击。",
	"U00K":"掘地穿刺沿直线突进并眩晕 2.17 秒。分散站位，横移躲开。",
	"Hjai":"极寒领域持续造成高额范围伤害。离开区域或打断引导。",
	"Ewar":"幻影突袭优先切入后排并触发恩赐解脱暴击。靠近前排寻求保护。",
	"Ofar":"毁灭大范围眩晕周围敌人。分散站位，留控制或魔免应对。",
}
var next_common := 0
var next_advanced := 0
var next_high := 0
var camp_tier := 0
var refreshes := 0


func min_tier_level(tier := camp_tier) -> int:
	if tier<=0: return 6
	if tier==1: return 9
	if tier==2: return 14
	return mini(22,16+2*(tier-2))


func _tier_level(b, tier: int, index: int) -> int:
	var low := min_tier_level(tier)
	var span := 5 if tier<=2 else 6
	return mini(25,maxi(low,b.loadout.level-1)+index%span)


func setup(b) -> void:
	camp_tier = 0
	refreshes = 0
	b.obstacles = Groups.terrain(b._rng)
	b.exploration.init_fog()
	# Reserve five clearings and the connecting paths before sampling the
	# rest of the map. Preserve the original southeast bonus encounter.
	var previous := START
	for i in ROUTE.size():
		var p: Vector2 = START+ROUTE[i]
		for o in b.obstacles.duplicate():
			if o.pos.distance_to(p)<174 or Geometry2D.get_closest_point_to_segment(o.pos,previous,p).distance_to(o.pos)<o.radius+62:
				b.obstacles.erase(o)
		previous = p
		b._create_squad(p,i+1,false,"trail")
	b._create_squad(Groups.OPENING[2],5,false,"centaurs")
	next_common = b._rng.randi_range(0,2)
	next_advanced = b._rng.randi_range(0,2)
	next_high = b._rng.randi_range(0,2)
	# Keep an equally rated non-immune camp beside the optional ancient pair.
	for i in 2:
		var p := START+Vector2(1010+440*i,410)
		for o in b.obstacles.duplicate():
			if o.pos.distance_to(p)<173: b.obstacles.erase(o)
		b._create_squad(p,13,false,"ancients" if i else "high")
	for i in range(8,Groups.CAMPS):
		var p := Groups.location(b,b._rng,false,Vector2.ZERO)
		if p==Vector2.ZERO:
			b._pending.append({"at":1.0,"from":Vector2.ZERO})
			continue
		var level: int = [6,7,8,9,10,11,12,13,14][i%9]
		b._create_squad(p,level,false)
	b.objective = b.squads[0]


func _alternate_near(b, p: Vector2, level: int) -> bool:
	for g in b.squads:
		if g.boss or g.captain_id<0 or g.get("ancient",false) or absi(g.level-level)>1: continue
		if g.home.distance_to(p)<=800.0: return true
	return false


func composition(b, pos: Vector2, level: int, boss: bool, kind: String) -> Array:
	var codes: Array
	if boss:
		var wave: int = b.hunts
		codes = ["B"]+ESCORTS[wave if wave<2 else 2+(wave-2)%3]
	elif kind=="trail":
		codes = TRAIL[level-1].duplicate()
	elif kind=="ancients" or (kind!="high" and camp_tier>0 and next_high%5==4 and _alternate_near(b,pos,level)):
		codes = ANCIENTS.duplicate()
		next_high += 1
	elif camp_tier>=3:
		codes = TIER3_CAMPS[next_high%TIER3_CAMPS.size()].duplicate()
		next_high += 1
	elif camp_tier==2:
		codes = TIER2_CAMPS[next_high%TIER2_CAMPS.size()].duplicate()
		next_high += 1
	elif camp_tier==1:
		codes = TIER1_CAMPS[next_advanced%TIER1_CAMPS.size()].duplicate()
		next_advanced += 1
	elif level<=8:
		codes = COMMON[next_common%COMMON.size()].duplicate()
		next_common += 1
	elif level<=12:
		codes = ADVANCED[next_advanced%ADVANCED.size()].duplicate()
		next_advanced += 1
	elif kind!="high" and next_high%4==3 and _alternate_near(b,pos,level):
		codes = ANCIENTS.duplicate()
		next_high += 1
	else:
		codes = HIGH[next_high%HIGH.size()].duplicate()
		next_high += 1
	var count: int = b.roster.size()
	if count<3 and not boss:
		while codes.size()>maxi(1,count):
			# Keep the special backliner in a two-person party.
			codes.remove_at(1)
	elif count>3:
		for i in count-3:
			if kind=="trail" and level<=3: codes.append("G")
			elif codes[0]=="black_dragon": codes.append("granite_golem")
			else: codes.append(COURSER)
	return codes


func configure(b, group: Dictionary, codes: Array, kind: String) -> void:
	var count: int = b.roster.size()
	var level: int = group.level
	var boss: bool = group.boss
	var opening := kind=="trail"
	var custom := opening and level<=3
	var ancient: bool = codes[0]=="black_dragon"
	var elite: bool = codes[0] in HERO_SPELLS
	if opening: group.trail_index = level
	group.ancient = ancient
	group.elite = boss or elite or ancient
	group.dota = not custom
	group.camp_tier = camp_tier
	# Three-hero squad (index 2) is the 1.0x authentic DOTA 1 (6.83d) anchor.
	var health: float = ([0.58,0.82,1.0,1.08,1.16,1.24] if boss else [0.68,0.86,1.0,1.08,1.16,1.24])[count-1]
	var offense: float = ([0.58,0.82,1.0,1.0,1.0,1.0] if boss else [0.72,0.88,1.0,1.0,1.0,1.0])[count-1]
	for i in codes.size():
		var u: Dictionary = group.members[i]
		var code: String = codes[i]
		if code=="B": continue
		if custom:
			# Smooth early transition camps 1-3 before full 6.83d creeps at camp 4.
			var hp_mult: float = [1.45,1.55,1.62][level-1]
			var dmg_mult: float = [0.62,0.34,0.36][level-1]
			u.max_hp = roundf(u.max_hp*health*hp_mult)
			u.base_max_hp = u.max_hp
			u.hp = u.max_hp
			u.dmg *= offense*dmg_mult
			u.spell_power *= offense*0.65
			if code=="G": u.special = ""
		else:
			_configure_guard(u,code,level,health,offense)
	if boss: return
	var xp: int = REWARDS[level-1] if opening else (180+42*level+(100 if elite or ancient else 0))
	var gold: int = 36+3*mini(15,level)+(TRAIL[level-1].size()-1 if opening else maxi(2,codes.size()-1))*(12+mini(15,level))
	if elite or ancient: gold += 42
	if camp_tier>0: gold += 18*camp_tier
	var left := codes.size()
	for u in group.members:
		u.camp_xp = floori(xp/float(left))
		u.camp_gold = floori(gold/float(left))
		xp -= u.camp_xp
		gold -= u.camp_gold
		left -= 1


func _configure_guard(u: Dictionary, code: String, level: int, health: float, offense: float) -> void:
	# Hunt's generic constructor supplies identity, inventory-independent drops
	# and pathing state. Replace the entire combat budget with authentic 6.83d data.
	for key in ["hero_skill","hero_item","hero_tip","champion","veteran","threat_scale"]: u.erase(key)
	var hero := code in HERO_SPELLS
	var data: Dictionary = Creeps683d.hero_record(code,level,camp_tier) if hero else Creeps683d.CREEPS[code]
	u.name = data.name
	u.kind = code
	u.camp_code = code
	u.camp_hero = hero
	u.camp_hint = HINTS[code]
	u.magic_immune = data.get("immune",false)
	u.camp_resist = data.get("resist",0.0)
	u.special = data.get("spell","")
	u.camp_cd = data.get("cd",0.0)
	u.camp_windup = data.get("windup",0.0)
	u.camp_aura = data.get("aura","")
	u.camp_stun = data.get("stun",0.0)
	u.camp_crit = data.get("crit",1.0)
	u.camp_hp_regen = data.get("hp_regen",0.0)
	if hero: u.camp_gear = data.gear
	else: u.erase("camp_gear")
	u.max_hp = roundf(data.hp*health)
	u.base_max_hp = u.max_hp
	u.hp = u.max_hp
	u.base_armor = data.armor
	u.armor = u.base_armor
	u.melee = data.reach<=180
	u.range = (minf(data.reach, 90.0) if u.melee else data.reach)*R.SCALE
	u.period = data.bat
	u.attack_point = 0.32
	u.hit_recovery = 0.16 if u.melee else 0.0
	u.projectile_speed = 0.0 if u.melee else 350.0
	u.base_speed = data.speed*R.SCALE
	u.speed = u.base_speed
	u.dmg = data.dmg*offense
	u.spell_power = data.get("spell_power",0.0)*offense
	u.next_cast = 0.0
	u.grade = "elite" if hero or u.magic_immune else ""


func _has_incoming(b, g: Dictionary) -> bool:
	for bolt in b.bolts:
		if bolt.friendly and b.enemy(bolt.target_id).get("squad_id",-1)==g.id:
			return true
	return b.rogue_magic.incoming(b,g)


func _remove_camp(b, index: int) -> Dictionary:
	var g: Dictionary = b.squads[index]
	for u in g.members:
		b._by_id.erase(u.id)
		b.enemies.erase(u)
		b._active.erase(u)
	b._by_squad.erase(g.id)
	b.squads.remove_at(index)
	if g.has("separate_aggro"): b.wilds.camp = {}
	return g


func retire(b) -> void:
	for i in range(b.squads.size()-1,-1,-1):
		var g: Dictionary = b.squads[i]
		if g.boss: continue
		var stale: bool = g.get("stale",false)
		var early: bool = b.loadout.level>=6 and g.get("trail_index",6)<=3
		if not stale and not early: continue
		if g.active or _has_incoming(b,g): continue
		var removed := _remove_camp(b,i)
		b._queue_respawn(removed)


func refresh_map(b) -> void:
	## Called after defeating a pursuer squad. Clear every non-boss low-level
	## camp (retiring active/in-flight camps once disengaged) and repopulate
	## the entire map at the new tier while preserving all chests and loot.
	camp_tier = maxi(camp_tier,b.defeated_hunts)
	refreshes += 1
	b._pending.clear()
	var kept := 0
	for i in range(b.squads.size()-1,-1,-1):
		var g: Dictionary = b.squads[i]
		if g.boss: continue
		if g.active or _has_incoming(b,g):
			g.stale = true
			kept += 1
			continue
		_remove_camp(b,i)
	var target: int = maxi(0,Groups.CAMPS-kept)
	var spawned := 0
	# Guarantee an ancient pair beside an equally rated non-immune bypass camp.
	if target>=2:
		var high_pos: Vector2 = b._location(false,Vector2.ZERO)
		if high_pos!=Vector2.ZERO:
			var high_lv := _tier_level(b,camp_tier,0)
			b._create_squad(high_pos,high_lv,false,"high")
			spawned += 1
			var ancient_pos := _pair_near(b,high_pos)
			if ancient_pos!=Vector2.ZERO:
				b._create_squad(ancient_pos,high_lv,false,"ancients")
				spawned += 1
	for i in range(spawned,target):
		var p: Vector2 = replacement(b,Vector2.ZERO)
		if p==Vector2.ZERO:
			b._pending.append({"at":b.clock+1.0,"from":Vector2.ZERO})
			continue
		b._create_squad(p,_tier_level(b,camp_tier,i),false)
	b.objective = {}


func _pair_near(b, anchor: Vector2) -> Vector2:
	for i in 32:
		var offset := Vector2.from_angle(TAU*i/16.0)*(460.0 if i<16 else 680.0)
		var p: Vector2 = anchor+offset
		if not Rect2(Vector2(145,180),Groups.WORLD_SIZE-Vector2(290,360)).has_point(p): continue
		if not b._outside_sight(p,false): continue
		if not Groups.spaced(p,b.obstacles,173.0) or not Groups.spaced(p,b.squads,317.0,"home"): continue
		if Groups.spaced(p,b.squads,185.0): return p
	return Vector2.ZERO


func respawn_level(b, p: Vector2) -> int:
	# Difficulty follows progression and never drops below the current map tier.
	var floor_lv := min_tier_level(camp_tier)
	for g in b.squads:
		if not g.get("ancient",false) or g.home.distance_to(p)>800: continue
		if not _alternate_near(b,g.home,g.level): return maxi(floor_lv,g.level)
	return mini(25,maxi(floor_lv,maxi(b.loadout.level-1,Groups.level_for(b,b._rng,false))))


func replacement(b, old: Vector2) -> Vector2:
	# Restore a cleared bypass on the next ordinary respawn, always in fog.
	for g in b.squads:
		if not g.get("ancient",false) or _alternate_near(b,g.home,g.level): continue
		for i in 32:
			var offset := Vector2.from_angle(TAU*i/16.0)*(510 if i<16 else 750)
			var p: Vector2 = g.home+offset
			if not Rect2(Vector2(145,180),Groups.WORLD_SIZE-Vector2(290,360)).has_point(p): continue
			if p.distance_to(old)<520 or not b._outside_sight(p,false): continue
			if not Groups.spaced(p,b.obstacles,173.0) or not Groups.spaced(p,b.squads,317.0,"home"): continue
			if Groups.spaced(p,b.squads,185.0): return p
	return b._location(false,old)


func next_trail(b) -> Dictionary:
	for g in b.squads:
		if g.has("trail_index") and not g.members.is_empty(): return g
	return {}
