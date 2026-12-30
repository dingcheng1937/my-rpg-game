extends "res://scenes/rpg/hunt_battle.gd"
## One simulation for the entire road. A cleared objective outlives its
## defenders. Rest replaces enemies, never heroes, builds or the run clock.
const FIRE_RADIUS := 148.0
const MAIL := 42
const STARTS := [
	Vector2.ZERO, Vector2(-60,-70), Vector2(-60,70),
	Vector2(-135,-82), Vector2(-135,92), Vector2(-201,8)
]

var fire_pos := SPAWN + Vector2(-114,8)
var camp_pos := SPAWN + Vector2(412,-44)
var elite_pos := SPAWN + Vector2(1130,4)
var camp := {}
var elite := {}
var camp_cleared := false
var reward_owner := -1
var rests := 0
var _size: int
var _engaged := false
var _elite_engaged := false


func _init(count := 3, seed_value := 18) -> void:
	_size = clampi(count,1,MAX_MEMBERS)
	super("journey",_size,seed_value)
	# The trail is on the map. Only living heroes reveal actual enemies.
	exploration._reveal(fire_pos,550.0)
	exploration._reveal(camp_pos,500.0)


func _offset(i: int) -> Vector2:
	return STARTS[i]


func _setup_world() -> void:
	# Keep the road traversable in formation, with cover on either side.
	var borders := [
		Vector2(-396,-201), Vector2(-180,-226), Vector2(65,-194),
		Vector2(245,-223), Vector2(500,-221), Vector2(710,-190),
		Vector2(900,-227), Vector2(1200,-230), Vector2(1440,-200),
		Vector2(-385,187), Vector2(-135,230), Vector2(145,193),
		Vector2(365,185), Vector2(580,231), Vector2(800,191),
		Vector2(1020,227), Vector2(1290,192)
	]
	for i in borders.size():
		obstacles.append({"pos":SPAWN+borders[i],"radius":42.0+4*(i%3),
			"kind":"rock" if i%3 == 2 else "tree"})
	_spawn_camp()


func _spawn_camp() -> void:
	camp = _create_squad(camp_pos,1 if _size < 3 else 2,false,"GGG",true)
	_deploy(camp,[Vector2.ZERO,Vector2(-52,-48),Vector2(46,65)])
	if not camp_cleared: objective = camp


func _spawn_elite() -> void:
	# A fixed elite patrol can disengage. Hunt's roaming bosses cannot.
	var roles := "GS" if solo else ("GGS" if _size == 2 else "GGSC")
	var level := 1 if solo else (2 if _size == 2 else _size+1)
	elite = _create_squad(elite_pos,level,false,roles,true)
	elite.elite = true
	EnemyAI.equip_captain(elite.members[0])
	_deploy(elite,[Vector2.ZERO,Vector2(-55,60),Vector2(88,-53),Vector2(108,43)])
	objective = elite


func _deploy(group: Dictionary, offsets: Array) -> void:
	for i in group.members.size():
		var u: Dictionary = group.members[i]
		u.home = group.home + offsets[i]
		u.pos = u.home
		u.dir = Vector2.LEFT


func _drops_chest(group: Dictionary) -> bool:
	return not camp_cleared and group.id == camp.id


func _engage(group: Dictionary) -> void:
	super(group)
	_engaged = true
	if not elite.is_empty() and group.id == elite.id:
		_elite_engaged = true


func _unsafe() -> bool:
	if not bolts.is_empty() or not effects.is_empty(): return true
	for group in squads:
		if group.active: return true
	return false


func _recover_skills(h: Dictionary) -> void:
	h.mp = h.max_mp
	h.cd.fill(0.0)


func _resolve_encounter() -> void:
	if phase != "fight":
		in_combat = false
		return
	# The normal sense timer is throttled. Check a nearby patrol again before
	# granting a recovery, especially on the tick that killed the last guard.
	in_combat = _unsafe()
	if _engaged and not in_combat:
		_sense()
		in_combat = _unsafe()
	if in_combat: return
	if _engaged:
		_engaged = false
		for h in party:
			if h.hp > 0: _recover_skills(h)
		if _elite_engaged and not elite.members.is_empty():
			_remove_patrol(elite)
			_spawn_elite()
			notice.emit("已脱战  ·  赤旗营地重新集结")
		else:
			notice.emit("已脱战  ·  法力和技能已恢复")
		_elite_engaged = false
	if not camp_cleared and camp.members.is_empty():
		camp_cleared = true
		exploration._reveal(elite_pos,540.0)
		_spawn_elite()
		_sense()
		in_combat = _unsafe()
		notice.emit("林道岗哨已清除  ·  E 分配锁子甲    向东挑战赤旗营地")
	elif camp_cleared and elite.members.is_empty():
		phase = "won"


func reward_available() -> bool:
	return phase == "fight" and camp_cleared and reward_owner < 0 and not in_combat and not _unsafe()


func give_reward(index: int) -> bool:
	if index < 0 or index >= party.size() or not reward_available(): return false
	var h: Dictionary = party[index]
	if h.hp <= 0: return false
	var slot: int = h.build.free_slot(MAIL)
	if slot < 0 or not h.build.claim(MAIL,slot,true): return false
	reward_owner = index
	chests.clear()
	cue.emit("pickup",h.pos,h.pos,0.0)
	notice.emit("%s 已装备锁子甲  ·  护甲提升" % h.name)
	return true


func rest_blocker() -> String:
	if phase != "fight": return "本局已结束"
	if in_combat or _unsafe(): return "仍有追兵或攻击尚未落地"
	var living := 0
	for h in party:
		if h.hp <= 0: continue
		living += 1
		if h.pos.distance_to(fire_pos) > FIRE_RADIUS:
			return "%s 尚未回到篝火旁" % h.name
	return "" if living else "小队已全灭"


func _remove_patrol(group: Dictionary) -> void:
	for u in group.members:
		enemies.erase(u)
		_by_id.erase(u.id)
	squads.erase(group)
	_by_squad.erase(group.id)


func rest() -> bool:
	if not rest_blocker().is_empty(): return false
	rests += 1
	for h in party:
		if command_queue != null: command_queue.clear(h.party_index)
		# Reset the actor in place so the selection and per-member stats survive.
		h.merge(_actor(h.id,"hero",SPAWN+_offset(h.party_index)),true)
		_idle(h)
		h.dir = Vector2.RIGHT
		h.hp = h.max_hp
		h.dead = false
		h.potions = 2
		h.potion_left = 0.0
		h.hold = false
		h.erase("attack_id")
		h.erase("bypass")
		_recover_skills(h)
	_remove_patrol(camp)
	_spawn_camp()
	# A captain can die before its guards. Rest before clearing that patrol
	# invalidates its drop, but never discards an earned, unassigned reward.
	if not camp_cleared: chests.clear()
	_active.clear()
	_project_selection()
	exploration.update(self)
	notice.emit("篝火休整  ·  全队已恢复    林道岗哨重新驻防")
	return true
