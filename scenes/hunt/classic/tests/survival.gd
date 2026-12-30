extends "res://scenes/hunt/tests/draft_progression_test.gd"
## Long runs use ordinary orders. No teleports, forced drops, injected skills,
## healing, damage, or schedule skipping. All choices come from the live draft.
const A = preload("res://scenes/hunt/classic/arsenal.gd")
const Hunt = preload("res://scenes/hunt/classic/battle.gd")
const ROUTES := [683,55,104]
const STAPLES := [Book.SEAL,Book.WAVE,A.RAZE,Book.SIPHON,Book.EMBERS,Book.CHAIN,Book.FROST,Book.HAMMER,Book.DRAIN,Book.ARROW,Book.REAP,A.SOUL,A.AURA]
var last_trade := 0.0
var trace := false
var opening := {}
var results: Array[Dictionary] = []


func _initialize() -> void:
	await process_frame
	trace = "--trace" in OS.get_cmdline_user_args()
	for index in A.Profiles.HUNT.size():
		var passed := 0
		for map_seed in ROUTES:
			if _run(index,map_seed): passed += 1
		_check(passed>0,"no first hunt cleared for hero %d" % index)
	for row in results: print(JSON.stringify(row))
	print("6.83d survival: %d normal games, %d failures" % [results.size(),failures])
	quit(1 if failures else 0)


func _check(valid: bool, reason: String) -> void:
	if not valid:
		push_error(reason)
		failures += 1


func _run(hero_index: int, map_seed: int) -> bool:
	boxes = 0
	drinks = 0
	waypoint = 0
	picks = 0
	last_trade = -100
	draft.seed = map_seed ^ 0x611244
	var run := A.new()
	run.preview_draft = map_seed==683
	run.start_build(hero_index,map_seed)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	var b := Hunt.new(run,map_seed)
	opening = b.squads.front()
	var first_clear := -1.0
	var first_chest := -1.0
	var low := 1.0
	var arrival := []
	var hp_by_wave := []
	var last_kill := 0
	b.start()
	for frame in range(60*456):
		if frame%12==0:
			_decide(b)
			if boxes>0 and first_chest<0:
				first_chest = b.clock
				_check(run.level==2 and picks==1,"choice before chest")
		b.step(b.DT)
		low = minf(low,b.hero.hp/b.hero.max_hp)
		if b.waves.size()>arrival.size():
			arrival.append(run.level)
			hp_by_wave.append(1.0)
		if b.boss_count>0:
			hp_by_wave[-1]=minf(hp_by_wave[-1],b.hero.hp/b.hero.max_hp)
		if trace and (frame%900==0 or b.kills!=last_kill):
			print("%.1f %d/%d %s L%d (%d kills) %d HP, %d mana, %s %s" % [b.clock,hero_index,map_seed,b.hero.pos,run.level,b.kills,b.hero.hp,b.hero.mp,run.slots,run.gear])
			last_kill = b.kills
		if b.phase!="fight": break
		if first_clear<0 and run.level>1:
			first_clear=b.clock
			_check(run.xp==230 and b.kills==3 and b.chests.size()==1,"shield rewards")
		while not run.pending_levels.is_empty():
			if not _pick(b):
				_check(false,"no legal draft")
				return false
		if b.waves.size()>=2 and b.boss_count==0: break
	var hunts := []
	for i in b.waves.size():
		var wave: Dictionary = b.waves[i]
		hunts.append([wave.hero,arrival[i],wave.spells.slice(0,7),snappedf(wave.defeated_at,0.1),snappedf(wave.cleared_at,0.1),roundi(100*hp_by_wave[i])])
	var one: bool = not b.waves.is_empty() and b.waves[0].cleared_at>0
	_check(first_clear>0 and first_chest>=first_clear,"initial camp and chest")
	_check(run.level==1+picks,"one skill choice per level")
	results.append({"hero":b.hero.name,"seed":map_seed,"level2":snappedf(first_clear,0.1),
		"chest":snappedf(first_chest,0.1),"level":run.level,"boxes":boxes,"picks":picks,
		"min":roundi(low*100),"hunts":hunts,"last":b.last_event if b.hero.hp<=0 else b.phase,
		"end":snappedf(b.clock,0.1),"skills":run.slots,"inventory":run.gear})
	return one


func _pick(b) -> bool:
	var run: A = b.loadout
	var choices := run.draft_skills()
	if choices.size()!=3: return false
	var best := -100
	var option := -1
	var dest := -1
	for id: int in choices:
		var skill: Dictionary = run.skill_rows[id]
		var upgrade := run.equipped(id)
		var free := -1
		for slot in (range(4,6) if skill.target=="passive" else range(4)):
			if run.slots[slot]<0:
				free = slot
				break
		var score := (26-STAPLES.find(id)) if id in STAPLES else 0
		if upgrade: score += 28
		elif free>=0: score += 20
		if id==Book.THUNDER and free>=0: score = 50
		if id in [Book.EMBERS,Book.SIPHON] and free>=0: score += 15
		if run.level==2 and id in run.profile.offer: score += 90
		if score>best:
			best=score
			option=choices.find(id)
			dest=free
	if not run.choose_skill(option): return false
	picks+=1
	if run.fresh_skill>=0:
		if dest<0: run.fresh_skill=-1
		else:
			var action: int = A.MIDDLE if run.fresh_skill==A.RAZE else run.fresh_skill
			if not run.assign_skill(action,dest,false): return false
	b.skill_changed()
	return true


func _shop(b) -> void:
	var run: A = b.loadout
	for i in range(run.bag.size()-1,-1,-1):
		var item: Dictionary = run.bag[i]
		if item.has("loot_value") and Items.price(item.item)>0: run.sell(i)
	for id in [79,113,131,62,59]:
		if id in run.gear or (id==113 and 131 in run.gear): continue
		var order := run.offer(id,true)
		if order.is_empty() or not order.restricted.is_empty() or order.price>run.gold: break
		if not run.forge(id,true,true): break
		if order.slots.is_empty(): run.equip(run.bag.size()-1,0 if id in [113,131] else (1 if id==62 else 4))
	b.sync_stats()


func _decide(b) -> void:
	var h: Dictionary = b.hero
	if not opening.members.is_empty():
		# Open just as a player can from the spawn camera.
		var unit: Dictionary = opening.members[0]
		if h.cast!="" or h.stun>0 or not b.approach.is_empty(): return
		if b.skill_id(0)==Book.WAVE and h.cd[0]<=0:
			b.cast_at(0,unit.pos)
			return
		if b.skill_id(0) in A.RAZES and not b.chasing and unit.pos.distance_to(h.pos)>220:
			b.pursue(unit.id)
			return
		_fight(b,unit)
		return
	if boxes==0 and not b.chests.is_empty():
		var box: Dictionary = b.nearest_chest()
		if box.is_empty():
			if not b.moving: b.move_to(b.chests[0].pos)
			return
		_loot(b,box)
	if b.clock-last_trade>=4.0 and b.clock>=b._danger_until:
		_shop(b)
		last_trade=b.clock
	if not b.approach.is_empty(): return
	super(b)
	if b.clock<180 or b.boss_count>0 or b.next_boss_at-b.clock<=19: return
	if b.moving or b.chasing or h.stun>0 or h.cast!="" or not _priority_target(b).is_empty(): return
	if h.hp<h.max_hp*0.75 or h.mp<h.max_mp*0.45: return
	if h.pos.distance_to(TRAIL[waypoint])<110: waypoint = (waypoint+1)%TRAIL.size()
	var target: Vector2 = TRAIL[waypoint]
	var best := INF
	for camp in b.squads:
		if not b.visible_at(camp.pos) or camp.level>b.loadout.level+1: continue
		var distance: float = h.pos.distance_to(camp.pos)
		if distance<best:
			best=distance
			target=camp.pos
	b.move_to(target)


func _priority_target(b) -> Dictionary:
	var choice := {}
	var best := INF
	for group in b.squads:
		if not group.active: continue
		for u in group.members:
			var dist: float = b.hero.pos.distance_to(u.pos)
			if u.hp<=0 or dist>280 or not b.visible_at(u.pos): continue
			var rank: float = dist+u.hp*0.16
			if u.kind in ["healer","sniper","caster"]: rank-=180
			if u.id==b.target_id: rank-=95
			if rank<best:
				best=rank
				choice=u
	return choice


func _fight(b, target: Dictionary) -> void:
	var h: Dictionary = b.hero
	var dist: float = h.pos.distance_to(target.pos)
	if not target.boss and target.level>b.loadout.level+1:
		b.move_to(_retreat(b,target,155))
		return
	for u: Dictionary in b.enemies:
		if u.cast=="" or not b.visible_at(u.pos): continue
		if u.cast in ["践踏","战争践踏","光击阵","近影压","中影压","远影压","curse"] and h.pos.distance_to(u.aim)<85:
			b.move_to(_retreat(b,u,130))
			return
	for e in b.magic.effects:
		if e.owner.id>0 and e.action==Book.SEAL and h.pos.distance_to(e.pos)<e.radius:
			b.move_to(_retreat(b,e.owner,125))
			return
	for i in 4:
		var id: int = b.skill_id(i)
		if id<0 or h.cd[i]>0 or h.mp<b.cost(i): continue
		if id in A.RAZES:
			var center: Vector2 = h.pos+h.dir*b.reach(i)
			if center.distance_to(target.pos)>b.radius(i)*0.8: continue
			if target.hp<48: continue
		elif id==A.NOVA or id in [Book.VAULT,Book.BLINK,Book.LEAP]: continue
		elif id==Book.BLOOM and h.hp>h.max_hp*0.68: continue
		elif id==Book.THUNDER and target.hp<300: continue
		elif id==Book.BARRIER and dist>180: continue
		elif id==Book.GALE and dist>b.radius(i): continue
		elif b._entry(i).target!="self" and dist>b.reach(i): continue
		elif target.hp<68 and not target.boss: continue
		if b.cast_at(i,target.pos,target.id): return
	if dist<91 and h.timer>0.32 and target.stun<=0 and b.kills>=3:
		if not b.moving: b.move_to(_retreat(b,target,93))
	elif not b.chasing or b.target_id!=target.id:
		b.pursue(target.id)
