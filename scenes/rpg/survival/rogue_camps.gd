extends RefCounted
## One-off trail and repeatable DOTA camps. Only the independent southeast
## clearing uses Wilds.camp; every other group owns its own aggro and return.
const Data = preload("res://scenes/hero_lab/encounter_data.gd")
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
const ESCORTS := [
	[COURSER,COURSER,PRIEST],[SATYR,KOBOLD,COURSER],
	[BEAR,KHAN,KOBOLD,COURSER,COURSER],[PRIEST,OWL,BEAR,COURSER,COURSER],
	[SATYR,OWL,KOBOLD,SATYR,COURSER],
]
const HERO_SPELLS := {"U00K":"burrow","Hjai":"freezing","Ewar":"ambush","Ofar":"ravage"}
const HINTS := {
	COURSER:"会追击靠近本营的单位。让前排拦住它。",
	KOBOLD:"加速光环提高同营移速。先击杀它再拉开距离。",
	PRIEST:"治疗受伤的同伴。沉默、眩晕或集火可以打断。",
	BEAR:"雷霆一击会造成伤害和减速。退到预警圈外。",
	KHAN:"战争践踏会眩晕附近单位。先分散，或打断蓄力。",
	SATYR:"冲击波沿预警线前进。横向移动避开。",
	OWL:"护甲光环保护同营敌人。普攻队优先击杀。",
	"black_dragon":"魔免。离开火球落点，用普攻或召唤物击杀。也可以绕行。",
	"granite_golem":"魔免。高护甲近战，适合拉开距离持续射击。",
	"U00K":"掘地穿刺沿直线突进并眩晕。分散站位，横移躲开。",
	"Hjai":"极寒领域会持续造成伤害。离开区域或打断引导。",
	"Ewar":"幻影突袭优先切入后排并造成重击。靠近前排寻求保护。",
	"Ofar":"毁灭会眩晕周围敌人。分散站位，留一人打断。",
}
var next_common := 0
var next_advanced := 0
var next_high := 0


func setup(b) -> void:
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
	elif level<=8:
		codes = COMMON[next_common%COMMON.size()].duplicate()
		next_common += 1
	elif level<=12:
		codes = ADVANCED[next_advanced%ADVANCED.size()].duplicate()
		next_advanced += 1
	elif kind=="ancients" or (kind!="high" and next_high%4==3 and _alternate_near(b,pos,level)):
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
	var health: float = ([0.38,0.70,1.0,1.15,1.3,1.45] if boss else [0.82,0.93,1.0,1.04,1.08,1.12])[count-1]
	var offense: float = ([0.38,0.7,1.0,1.0,1.0,1.0] if boss else [0.62,0.83,1.0,1.0,1.0,1.0])[count-1]
	for i in codes.size():
		var u: Dictionary = group.members[i]
		var code: String = codes[i]
		if code=="B": continue
		if custom:
			u.max_hp = roundf(u.max_hp*health*0.78)
			u.hp = u.max_hp
			u.dmg *= offense*(0.57 if level==1 else 0.32)
			u.spell_power *= offense*0.45
			if code=="G": u.special = ""
		else:
			_configure_guard(u,code,level,health,offense,opening,boss)
	if boss: return
	var xp: int = REWARDS[level-1] if opening else (220+57*level+(120 if elite or ancient else 0))
	var gold: int = 32+2*mini(10,level)+(TRAIL[level-1].size()-1 if opening else 2)*(10+mini(10,level))
	if elite or ancient: gold += 28
	var left := codes.size()
	for u in group.members:
		u.camp_xp = floori(xp/float(left))
		u.camp_gold = floori(gold/float(left))
		xp -= u.camp_xp
		gold -= u.camp_gold
		left -= 1


func _configure_guard(u: Dictionary, code: String, level: int, health: float, offense: float, opening: bool, boss: bool) -> void:
	# Hunt's generic constructor supplies identity, inventory-independent drops
	# and pathing state. Replace the entire combat budget, including elite mods.
	for key in ["hero_skill","hero_item","hero_tip","champion","veteran","threat_scale"]: u.erase(key)
	var hero := code in HERO_SPELLS
	var data: Dictionary
	if hero:
		var source: Dictionary = R.Roster.HEROES[code]
		var s: Dictionary = source.stats
		data = {"name":source.name,"hp":s.uhpm+19*(s.ustr+s.ustp*(level-1)),
			"dmg":s.ua1b+s.ua1d*(s.ua1s+1)*0.5+20,"armor":s.udef+2,"bat":s.ua1c,
			"reach":s.ua1r,"speed":s.umvs,"spell":HERO_SPELLS[code],"cd":10.0,"windup":0.9}
	else:
		data = Data.CREEPS[code]
	u.name = "半人马先行者" if code==COURSER else data.name
	u.kind = code
	u.camp_code = code
	u.camp_hero = hero
	u.camp_hint = HINTS[code]
	u.magic_immune = data.get("immune",false)
	u.camp_resist = 0.25 if hero else data.get("resist",0.0)
	u.special = data.get("spell","")
	u.camp_cd = data.get("cd",0.0)
	u.camp_windup = data.get("windup",0.0)
	u.camp_aura = data.get("aura","")
	var scale := 0.37 if opening else (0.51+0.038*(level-6))
	if boss: scale *= 0.75
	if hero: scale *= 1.14
	u.max_hp = roundf(data.hp*health*scale)
	u.hp = u.max_hp
	u.base_armor = data.armor+maxf(0,level-6)*0.18
	u.armor = u.base_armor
	u.melee = data.reach<=180
	u.range = data.reach*R.SCALE+(R.HULL if u.melee else 0.0)
	u.period = data.bat
	u.attack_point = 0.32
	u.hit_recovery = 0.16 if u.melee else 0.0
	u.projectile_speed = 0.0 if u.melee else 350.0
	u.base_speed = data.speed*R.SCALE*(0.82 if not boss else 1.04)
	u.speed = u.base_speed
	var factor := 0.84 if opening else 1.15+0.09*(level-6)
	if boss: factor *= 0.85
	u.dmg = data.dmg*factor*offense
	u.spell_power = (38+5*level)*offense*(0.8 if opening else 1.0)
	u.next_cast = 0.0
	u.grade = "elite" if hero or u.magic_immune else ""


func retire(b) -> void:
	if b.loadout.level<6: return
	for i in range(b.squads.size()-1,-1,-1):
		var g: Dictionary = b.squads[i]
		if g.get("trail_index",6)>3 or g.active: continue
		# A bolt already in flight must still connect. A hit may re-engage
		# this group, in which case it gets to finish the fight as usual.
		var incoming := false
		for bolt in b.bolts:
			if bolt.friendly and b.enemy(bolt.target_id).get("squad_id",-1)==g.id:
				incoming = true
				break
		if incoming or b.rogue_magic.incoming(b,g): continue
		for u in g.members:
			b._by_id.erase(u.id)
			b.enemies.erase(u)
			b._active.erase(u)
		b._by_squad.erase(g.id)
		b.squads.remove_at(i)
		b._queue_respawn(g)


func respawn_level(b, p: Vector2) -> int:
	# Difficulty follows progression even for players ahead of the timer.
	for g in b.squads:
		if not g.get("ancient",false) or g.home.distance_to(p)>800: continue
		if not _alternate_near(b,g.home,g.level): return g.level
	return maxi(6,maxi(b.loadout.level-1,Groups.level_for(b,b._rng,false)))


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
