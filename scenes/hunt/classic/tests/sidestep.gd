extends "res://scenes/hunt/classic/tests/survival.gd"
## Compare visible locks, retreating along the traversed route and using
## the skill library. Only the response policy changes from the normal games.
const POLICIES := ["base","sidestep","retreat","library","both"]
var react := false
var fallback := false
var equip_all := false
var acquired := -1.0
var withdrawal := false
var trail: Array[Vector2] = []
var safe := Vector2.ZERO
var first_retreat := -1.0
var last_time := 0.0
var moves := 0
var observed := []
var current_id := -1
var until := -1.0


func _initialize() -> void:
	await process_frame
	for change in POLICIES:
		react = change!="base"
		fallback = change in ["retreat","both"]
		equip_all = change in ["library","both"]
		_reset_policy()
		_run(1,683)
		print("strategy=",change," library=",acquired," moves=",moves," shots=",observed.slice(0,4)," first retreat=",first_retreat," ",JSON.stringify(results.back()))
	for row in results:
		_check(row.level2==results[0].level2 and row.chest==results[0].chest,"same opening")
	# Completing both hunts ends a winning run immediately.
	var dodged: Dictionary = results[1]
	var cleared: bool = dodged.hunts.size()==2 and dodged.hunts[1][4]>0
	_check(cleared or dodged.end>results[0].end,"sidestep clears both hunts or survives longer")
	_check(results[2].hunts.size()>0,"early retreat reaches wave one")
	var final: Dictionary = results.back()
	_check(final.hunts.size()==2 and final.hunts[1][4]>0 and final.min>0,"mixed build clears both hunts")
	_check(first_retreat>0,"a timely retreat")
	print("Hunt sidestep: 5 runs, %d failures" % failures)
	quit(1 if failures else 0)


func _reset_policy() -> void:
	acquired=-1
	current_id=-1
	until=-1
	moves=0
	observed.clear()
	trail.clear()
	withdrawal=false
	last_time=0
	first_retreat=-1


func _retreat_to_safety(b) -> bool:
	var h: Dictionary=b.hero
	if not fallback or b.boss_count>0 or not opening.members.is_empty(): return false
	if not withdrawal and h.hp>=h.max_hp*0.74 and b.clock>last_time+0.6:
		last_time=b.clock
		trail.append(h.pos)
		if trail.size()>40: trail.pop_front()
	if not withdrawal and h.hp<h.max_hp*0.54 and not _priority_target(b).is_empty() and not trail.is_empty():
		if first_retreat<0: first_retreat=snappedf(b.clock,0.1)
		withdrawal=true
		safe=trail[0]
		for i in range(trail.size()-1,-1,-1):
			safe=trail[i]
			if h.pos.distance_to(safe)>=420: break
	if withdrawal:
		if h.stun>0: return true
		if h.hp>h.max_hp*0.83 or h.pos.distance_to(safe)<36:
			withdrawal=false
			trail.clear()
			return false
		if h.hp<h.max_hp*0.61: b.use_potion(0)
		if not b.moving or b.destination.distance_to(safe)>25:
			b.move_to(safe)
		return true
	return false


func _decide(b) -> void:
	if b.clock<until or _retreat_to_safety(b): return
	if equip_all and acquired<0 and b.loadout.learned_rank(A.RAZE)>0 and b.clock>=b._danger_until:
		for pair in [[A.RAZE,2],[A.FAR,3]]:
			if b.loadout.slots[pair[1]]<0:
				_check(b.loadout.assign_skill(pair[0],pair[1],true),"use a library action")
		b.skill_changed()
		acquired = snappedf(b.clock,0.1)
	for u in b.enemies:
		if u.cast!="snipe" or u.cast_left>b.EnemyAI.SHOT_LOCK or b.hero.stun>0 or not b.visible_at(u.pos): continue
		var pos: Vector2 = b.hero.pos
		var closest := Geometry2D.get_closest_point_to_segment(pos,u.pos,u.aim)
		if u.id!=current_id:
			current_id=u.id
			observed.append([snappedf(b.clock,0.1),roundi(b.hero.hp)])
		if not react or pos.distance_to(closest)>b.EnemyAI.SHOT_WIDTH+6: continue
		var side: Vector2 = u.pos.direction_to(u.aim).orthogonal()
		if side.dot(pos-closest)<0: side=-side
		if b.is_blocked(pos,pos+side*58.0): side=-side
		b.move_to(pos+side*58.0)
		moves+=1
		until=b.clock+u.cast_left
		return
	super(b)
