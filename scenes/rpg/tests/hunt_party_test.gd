extends SceneTree
## Deterministic acceptance replays on live Hunt formations. Direct constructors
## avoid loading either the record preferences or the campaign save.
const Hunt = preload("res://scenes/hunt/battle.gd")
const Party = preload("res://scenes/rpg/hunt_battle.gd")
const Build = preload("res://scenes/hunt/loadout.gd")
const SEED := 18
const DT := 1.0/60
var checks := 0
var failures := 0

func _initialize() -> void:
	for test in [_solo, _camp, _aggro, _rush, _pressure, _six]:
		_check(test.call()==true,"%s completed" % test.get_method())
	print("RPG Hunt: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _solo() -> bool:
	var run := Build.new()
	run.start_build(2,SEED)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	var original := Hunt.new(run,SEED)
	original.start()
	var solo := Party.new("hunt",1,SEED)
	var pack := solo.objective
	_check(solo.hero.build.ranger and solo.party.size()==1,"single ranger")
	_check(solo.obstacles==original.obstacles and solo.squads.size()==original.squads.size(),"same v4 world")
	_check(pack.home==original.squads[0].home and pack.level==1 and pack.members.size()==3,"same opening camp")
	for i in pack.members.size():
		var foe: Dictionary = pack.members[i]
		var reference: Dictionary = original.squads[0].members[i]
		_check(foe.kind=="guard" and foe.pos==reference.pos and foe.hp==reference.hp and foe.id==reference.id,"same guard")
	var ref := _route(original,false)
	var actual := _route(solo,true)
	print("seed 18  home ",pack.home,"  v4 ",ref,"  solo ",actual)
	for key in ["arrow","rush","chest"]:
		_check(ref[key]>0 and actual[key]>0,key+" present in both runs")
	_check(absf(ref.arrow-actual.arrow)<=DT+0.0001,"same Q timing")
	_check(absf(ref.rush-actual.rush)<=DT+0.0001 and absf(ref.chest-actual.chest)<=DT+0.0001,"same rush and chest timing")
	_check(ref.drop==pack.id and actual.drop==pack.id,"same squad chest")
	return true

func _route(b, party: bool) -> Dictionary:
	var group: Dictionary = b.squads[0]
	var captain: Dictionary = group.members[0]
	var log := {"arrow":-1.0,"rush":-1.0,"chest":-1.0,"drop":-1}
	if party: b.command("attack",captain.pos,captain.id)
	else: b.pursue(captain.id)
	for i in 900:
		if i==48:
			if party: b.command("cast",captain.pos)
			else: b.cast_at(0,captain.pos)
		b.step(DT)
		if log.arrow<0 and b.hero.cd[0]>0:
			log.arrow = b.clock
			if party: b.command("attack",captain.pos,captain.id)
			else: b.pursue(captain.id)
		if log.rush<0 and group.members.any(func(u):return u.cast=="rush"): log.rush = b.clock
		if not b.chests.is_empty():
			log.chest = b.clock
			log.drop = b.chests.front().squad_id
			break
	return log

func _camp() -> bool:
	var b := Party.new("hunt",3,SEED)
	var pack := b.objective
	var captain: Dictionary = pack.members[0]
	var guard := b.party[0]
	var ranger := b.party[1]
	var mage := b.party[2]
	b.command("attack",captain.pos,captain.id)
	b.select_member(1)
	for i in 180:
		b.step(DT)
		if pack.active: break
	_check(pack.active and not b.squads[1].active and b.hero.id==ranger.id,"vanguard alone pulls first pack")
	_check(captain.victim==guard.id,"AI acquires unselected guard")
	_check(b.command("cast",captain.pos),"ranger Q")
	b.select_member(2)
	b.command("stop")
	b.step(0.4)
	_check(mage.stopped and mage.fired==0 and ranger.fired==1 and guard.order=="attack","only mage stopped")
	_check(b.command("cast",captain.pos),"mage Q")
	b.select_member(0)
	b.step(0.1)
	_check(mage.moving and mage.order=="cast" and mage.fired==0 and mage.mp==mage.max_mp,"mage closes distance on original order")
	for i in 100:
		b.step(DT)
		if guard.pos.distance_to(captain.pos)<85: break
	_check(b.command("cast",captain.pos),"vanguard Q")
	b.select_member(2)
	for i in 180:
		b.step(DT)
		if mage.fired and guard.fired: break
	for h in b.party:
		_check(h.fired==1 and h.mp==h.max_mp-h.build.skill_rows[h.build.slots[0]].cost[0],"one cast per source")
	var drop := false
	var last := -1
	for i in 1800:
		if not drop and not b.chests.is_empty():
			drop = true
			_check(b.chests[0].squad_id==pack.id and b.remaining()>0 and b.phase=="fight","captain chest before victory")
		if b.phase!="fight": break
		var foe: Dictionary = pack.members[0]
		if last!=foe.id:
			for h in b.party:
				if not b.select_member(h.party_index): continue
				b.command("attack",foe.pos,foe.id)
			last = foe.id
		b.step(DT)
	_check(drop and pack.members.is_empty() and b.kills==3 and b.phase=="won","last original guard ends trial")
	_check(b.squads.size()==b.Groups.CAMPS-1,"other camps preserved")
	for h in b.party:
		_check(h.dealt>0 and h.potions==2 and h.fired==1,"manual skill and potion policy")
		print("  ",h.name," damage ",snappedf(h.dealt,0.1)," mana ",h.max_mp-h.mp," taken ",snappedf(h.taken,0.1))
	print("camp ",b.phase," at ",snappedf(b.clock,0.01),"s, ",b.order_log.size()," accepted orders")
	return true

func _aggro() -> bool:
	var b := Party.new("hunt",3,SEED)
	var first := b.objective
	var west := b.squads[1]
	for h in b.party: h.hold = true
	b.party[0].pos = first.home + Vector2.LEFT*110
	b.party[1].pos = west.home + Vector2.RIGHT*110
	b.select_member(2)
	b.step(0.15)
	_check(first.active and west.active and b.in_combat,"two different scouts pull different packs")
	b.party[0].pos = west.home
	b.party[2].pos = west.home+Vector2.DOWN*90
	b.step(0.15)
	_check(not first.active and west.active and b.in_combat,"partial disengage stays in combat")
	for h in b.party: h.pos = b.SPAWN+Vector2(40*h.party_index,-900)
	b.step(0.15)
	_check(not first.active and not west.active,"both packs return")
	var scout := b.party[0]
	scout.pos = first.home
	_check(b.visible_at(first.home),"live scout contributes vision")
	b.wound(scout,9999.0,"test",false)
	b.step(DT)
	_check(not b.visible_at(first.home) and b.pick(first.members[0].pos)==-1,"no vision from casualty")
	return true

func _rush() -> bool:
	var b := Party.new("hunt",3,SEED)
	var pack := b.objective
	b.command("attack",pack.home,pack.captain_id)
	for i in 350:
		b.step(DT)
		for u in pack.members:
			if u.cast!="rush" or u.rushing: continue
			var aim: Vector2 = u.aim
			var id: int = u.victim
			b.select_member((b.members[id].party_index+1)%3)
			b.step(0.45)
			_check(u.cast=="rush" and u.aim==aim and u.victim==id,"switch does not redirect rush")
			return true
	return false

func _pressure() -> bool:
	var b := Party.new("pressure",3,SEED)
	var pack := b.objective
	_check(b.clock==180.0 and pack.level==5 and b.squads.size()==1 and pack.boss,"first pursuit wave only")
	_check(pack.members.map(func(u): return u.kind)==["boss","guard","healer","sniper"],"BGHS")
	var sniper: Dictionary = pack.members.back()
	var arrow := {}
	var locked := {}
	for i in 1500:
		b.step(DT)
		for bolt in b.bolts:
			if bolt.source_id!=sniper.id: continue
			arrow = bolt
			locked = b.members[bolt.target_id]
			break
		if not arrow.is_empty() or b.phase!="fight": break
	_check(not arrow.is_empty(),"live sniper projectile")
	if arrow.is_empty(): return false
	b.select_member(locked.party_index)
	b.select_member((locked.party_index+1)%3)
	var other := b.hero
	_check(other.id!=locked.id and not arrow.friendly,"switched after hostile launch")
	var from: float = b.damage_taken.get(sniper.name+"普攻",0.0)
	var prior := {}
	for i in 100:
		for h in b.party: prior[h.id] = h.hp
		b.step(DT)
		if not arrow in b.bolts: break
	var amount: float = b.damage_taken.get(sniper.name+"普攻",0.0) - from
	_check(amount>0 and is_equal_approx(amount,prior[locked.id]-locked.hp),"sniper hits locked member exactly once")
	_check(other.hp==prior[other.id] and locked.hp>0,"no damage transferred")
	print("sniper ",sniper.id," -> ",locked.id," while selecting ",other.id," damage ",snappedf(amount,0.1))
	b.select_member(locked.party_index)
	b.wound(locked,9999,"test",false)
	b.step(DT)
	_check(locked.dead and b.phase=="fight" and b.hero.hp>0 and b.hero.id!=locked.id,"casualty transfers control")
	if b.hero.stun>0:
		_check(not b.command("move",b.SPAWN),"takeover cannot break an existing stun")
		b.step(b.hero.stun+DT)
	_check(b.command("move",b.hero.pos+Vector2.LEFT*90),"survivor accepts command")
	b.step(0.5)
	_check(b.hero.moving and b.in_combat,"survivors fight on")
	return true

func _six() -> bool:
	var b := Party.new("hunt",6,SEED)
	for h in b.party:
		_check(b.select_member(h.party_index) and b.command("cast",b.objective.home),"six independent Q orders")
	b.step(2.8)
	for h in b.party:
		_check(h.fired==1 and h.cd[0]>0 and h.orders==1,"no duplicate release")
	return true
