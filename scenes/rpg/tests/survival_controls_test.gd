extends SceneTree
## Use real squad attack, cast, projectile and order paths against a stationary
## opponent. Times are simulation steps, independent of frame batching.
const Battle = preload("res://scenes/rpg/survival/battle.gd")
var checks := 0
var failures := 0
var trace: Array = []


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _initialize() -> void:
	await process_frame
	for test in [_timing,_release,_append_swing,_spells,_cover,_approach,_march,_alert,_strict_stop]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival controls: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _range(index := 1, distance := 145.0) -> Battle:
	var b := Battle.new(18)
	b.enemies.clear()
	b.squads.clear()
	b._by_id.clear()
	b._by_squad.clear()
	b.obstacles.clear()
	b.select_member(index)
	for h in b.party:
		h.pos = b.SPAWN if h == b.hero else b.SPAWN+Vector2(-650,h.party_index*100)
		h.dir = Vector2.RIGHT
	var g := b._create_squad(b.SPAWN+Vector2.RIGHT*distance,1,false,"G",true)
	var u: Dictionary = g.members[0]
	u.pos = g.home
	u.stun = 300.0
	u.max_hp = 5000.0
	u.hp = u.max_hp
	return b


func _event(kind: String, _from: Vector2, _to: Vector2, _value: float, b: Battle) -> void:
	if kind in ["focus","arrow","hit","cast_q"]:
		trace.append([kind,roundi(b.clock/b.DT)])


func _trace(fps: int, facing: Vector2, distance: float) -> Array:
	var b := _range(1,distance)
	b.hero.dir = facing
	trace = []
	b.cue.connect(_event.bind(b))
	var u := b.enemies[0]
	b.command("attack",u.pos,u.id)
	for i in fps*4:
		b.step(1.0/fps)
		if b.current().shots >= 2: break
	b.cue.disconnect(_event.bind(b))
	return trace.duplicate()


func _timing() -> bool:
	var first: Array[int] = []
	for pose in [[Vector2.RIGHT,145.0],[Vector2.LEFT,145.0],[Vector2.RIGHT,390.0]]:
		var log := _trace(60,pose[0],pose[1])
		print("Ranger · direction ",pose[0]," · distance ",pose[1]," · 60 Hz ",log)
		for fps in [30,120]:
			_check(log == _trace(fps,pose[0],pose[1]),"same launch, hit and next launch at %d fps" % fps)
		if log.size()!=4: return false
		_check(log[0]==["focus",0] and log[1][0]=="arrow" and log[2][0]=="hit" and log[3][0]=="arrow","acknowledge immediately, then release, impact and re-arm")
		_check(log[1][1] < log[2][1] and log[2][1] < log[3][1],"separate hit and launch")
		first.append(log[1][1])
	_check(first[1]>first[0] and first[2]>first[0],"turning and walking take time")
	return true


func _point(h: Dictionary) -> int:
	return ceili(h.build.stats.attack_point/Battle.DT-0.000001)


func _release() -> bool:
	for index in [0,1]:
		for interrupt in ["stop","move"]:
			var b := _range(index,60.0 if index==0 else 145.0)
			var h := b.hero
			var u := b.enemies[0]
			for tick in _point(h)-1:
				b.command("attack",u.pos,u.id)
				b.step(b.DT)
			_check(h.windup>0 and h.attacks==0,"click spam preserves unfinished swing")
			b.command(interrupt,h.pos+Vector2.DOWN*60)
			b.step(b.DT)
			_check(u.hp==u.max_hp and h.attacks==0 and b.bolts.is_empty() and h.timer==0,"cancel one tick before impact "+interrupt)
			h.dir = Vector2.RIGHT
			b.command("attack",u.pos,u.id)
			b.step(_point(h)*b.DT)
			var fired := b.clock
			_check(h.attacks==1 and h.windup<0 and h.timer>0,"release commits timer")
			_check((index==1 and u.hp==u.max_hp and b.bolts.size()==1) or (index==0 and u.hp<u.max_hp),"melee hits on release, arrow still in flight")
			b.command("move",h.pos+Vector2.DOWN*80)
			b.step(b.DT)
			b.select_member(2)
			b.command_for(h,"attack",u.pos,u.id)
			var cycle := ceili(h.build.stats.period/b.DT-0.000001)
			b.step((cycle-2)*b.DT)
			_check(h.attacks==1 and b.actors[index].hits==1 and u.hp<u.max_hp and b.bolts.is_empty(),"one hit follows retreat and caster switch")
			b.step(b.DT)
			_check(h.attacks==2 and is_equal_approx(h.released_at-fired,cycle*b.DT),"movement cannot shorten attack cycle")
	return true


func _append_swing() -> bool:
	for temporary in [false,true]:
		for paused in [false,true]:
			var b := _range()
			var h := b.hero
			if temporary:
				h = b.add_companion(b.current(),"archer",35,10)
				h.pos = b.SPAWN
				b.hero.pos -= Vector2.RIGHT*400
			b.command_for(h,"guard")
			var duration: int = ceili(h.attack_point/b.DT-0.000001) if temporary else _point(h)
			b.step((duration-1)*b.DT)
			_check(h.windup>0 and h.attacks==0 and h.hold,"automatic attack started")
			var retreat := {"action":"move","point":h.pos+Vector2.DOWN*90,"target":-1}
			b.command_queue.issue(b,h,retreat,true,paused)
			b.step(b.DT)
			_check(h.attacks==1 and b.bolts.size()==1 and h.hold,"Shift lets the pending arrow leave")
			b.step(b.DT)
			_check(h.order=="move" and h.goal==retreat.point and h.timer>0,"Shift leaves immediately after release")
	var b := _range()
	var h := b.hero
	var u := b.enemies[0]
	b.command("attack",u.pos,u.id)
	b.command_queue.issue(b,h,{"action":"move","point":h.pos+Vector2.DOWN*90,"target":-1},true,false)
	b.step(1.6)
	_check(h.attacks==2 and h.order=="attack" and b.command_queue.plans_for(1).size()==1,"explicit focus continues until target falls")
	return true


func _spells() -> bool:
	for action in ["move","stop","attack","queued"]:
		var b := _range()
		var h := b.hero
		var u := b.enemies[0]
		b.command("attack",u.pos,u.id)
		_check(b.command("skill_0",u.pos,u.id) and h.cast!="","manual cast")
		b.step((ceili(h.cast_left/b.DT)-1)*b.DT)
		_check(h.cast!="" and h.mp==h.max_mp and h.cd[0]==0,"uncommitted cast one step before release")
		var p: Vector2 = h.pos+Vector2.DOWN*115
		if action=="queued":
			b.command_queue.issue(b,h,{"action":"move","point":p,"target":-1},true,false)
			b.step(2*b.DT)
			_check(h.cast=="" and h.mp<h.max_mp and h.cd[0]>0 and h.order=="move" and h.goal==p,"Shift waits for cast and displaces old pursuit")
		else:
			b.command(action,p,u.id)
			b.step(2*b.DT)
			_check(h.cast=="" and h.mp==h.max_mp and h.cd[0]==0 and b.effects.is_empty(),action+" cancels pending spell without payment")
	return true


func _cover() -> bool:
	for dodge in [false,true]:
		var b := _range(2,210.0)
		var h := b.hero
		var u := b.enemies[0]
		h.build.known[b.Book.HUSH] = 1
		h.build.slots[1] = b.Book.HUSH
		h.build.sync_skills()
		b.obstacles.append({"kind":"rock","pos":h.pos+Vector2(99,48 if dodge else 0),"radius":33.0})
		_check(b.command("skill_1",u.pos,u.id),"start targeted spell order")
		b.step(b.DT)
		if dodge:
			_check(h.cast!="","start in the open")
			u.pos.y += 86
			b.step(0.25)
			_check(b.is_blocked(h.pos,u.pos) and h.cast=="" and h.cd[1]==0 and h.mp==h.max_mp and u.hp==u.max_hp,"cover before release cancels without payment")
		else:
			b.select_member(0)
			b.step(0.2)
			_check(h.order=="cast" and h.cast=="" and h.cd[1]==0 and u.hp==u.max_hp,"no spell through a rock")
			for t in 150:
				b.step(b.DT)
				if h.cd[1]>0: break
			_check(h.cd[1]>0 and u.hp<u.max_hp and not b.is_blocked(h.pos,u.pos),"original caster rounds the rock, then releases")
	return true


func _approach() -> bool:
	for cancel in ["none","move","swap","lost"]:
		var b := _range(2,280.0)
		var h := b.hero
		var u := b.enemies[0]
		var l = h.build
		l.claim(104,0)
		b.current().sync_stats()
		h.mp = h.max_mp
		_check(b.command("item_0",u.pos,u.id),"accept distant staff order")
		b.select_member(1)
		b.step(0.25)
		_check(h.pos.x>b.SPAWN.x and h.order=="cast" and h.mp==h.max_mp and l.item_cd(0)==0,"walk before payment")
		match cancel:
			"move": b.command_for(h,"move",h.pos+Vector2.DOWN*120)
			"swap":
				l.unequip(0)
				l.claim(104,0)
			"lost": u.pos += Vector2.RIGHT*1000
		b.step(1.2)
		if cancel=="none":
			_check(h.mp<h.max_mp and l.item_cd(0)>0 and u.get("item_invulnerable",false) and b.hero.mp==b.hero.max_mp,"only original caster pays in range")
		else:
			_check(l.item_cd(0)==0 and not u.get("item_invulnerable",false) and h.order!="cast","discard stale item order on "+cancel)
	return true


func _march() -> bool:
	for index in [0,1]:
		var b := _range(index,205.0)
		var h := b.hero
		var u := b.enemies[0]
		u.hp = 1
		var goal: Vector2 = h.pos+Vector2.RIGHT*395
		b.command("attack_move",goal)
		b.step(0.7)
		_check(h.order=="attack_move" and h.goal==goal,"keep march through combat")
		b.step(4.0)
		_check(u.hp<=0 and h.order=="idle" and h.pos.distance_to(goal)<1,"continue to original point after target dies")
	var w := _range()
	var foe := w.enemies[0]
	w.command("move",w.hero.pos+Vector2(315,65))
	w.step(1.8)
	_check(w.hero.attacks==0 and w.hero.order=="move" and foe.hp==foe.max_hp,"right click ground ignores nearby enemies")
	return true


func _alert() -> bool:
	var b := _range(0,153.0)
	var u := b.enemies[0]
	var h := b.hero
	var anchor: Vector2 = h.pos
	b.command("guard")
	b._attacker = u
	b.wound(h,10,"普攻",false)
	b.step(0.6)
	_check(h.pos==anchor and h.hold and h.attacks==0,"hold resists retaliation")
	u.pos = anchor+Vector2.RIGHT*60
	b.step(0.7)
	_check(h.attacks>0 and h.pos==anchor,"hold swings without chasing")
	u.pos = anchor+Vector2.RIGHT*153
	b.command("stop")
	b.step(b.DT)
	b._attacker = u
	b.wound(h,10,"普攻",false)
	b.step(0.3)
	_check(not h.hold and not h.stopped and h.order=="attack" and h.pos.x>anchor.x,"stop returns to alert and can retaliate")
	return true


func _stop_range(rogue: bool) -> Battle:
	var b: Battle = Battle.new(683,false,3,Battle.ROGUE) if rogue else Battle.new(18)
	b.enemies.clear()
	b.squads.clear()
	b._by_id.clear()
	b._by_squad.clear()
	b.obstacles.clear()
	b.select_member(1)
	var anchor: Vector2 = b.SPAWN
	for h in b.party:
		h.pos = anchor if h == b.hero else anchor+Vector2(-650,h.party_index*100)
		h.dir = Vector2.RIGHT
	var g := b._create_squad(anchor+Vector2.RIGHT*145.0,1,false,"G",true)
	var u: Dictionary = g.members[0]
	u.pos = g.home
	u.stun = 300.0
	u.max_hp = 5000.0
	u.hp = u.max_hp
	return b


func _strict_stop() -> bool:
	for rogue in [false,true]:
		var b := _stop_range(rogue)
		var h := b.hero
		var a = b.actors[h.party_index]
		var u: Dictionary = b.enemies[0]
		var anchor: Vector2 = h.pos
		var label: String = "rogue" if rogue else "mixed"
		# Idle in-range unit attacks automatically without chasing.
		b.step(1.6)
		_check(h.attacks>0 and h.pos==anchor and h.order=="idle" and not h.stopped,
			"%s idle auto-attacks in range without pursuing" % label)
		# H is a strict stop: neither auto-attack nor retaliation nor pursuit.
		_check(b.command_for(h,"stance") and h.hold and h.stopped,"%s H issues strict stop" % label)
		var attacks: int = h.attacks
		b._attacker = u
		b.wound(h,10,"普攻",false)
		b.step(2.0)
		_check(h.attacks==attacks and h.pos==anchor and h.windup<0 and not a.chasing,
			"%s H blocks auto-attack, retaliation and pursuit" % label)
		# S cancels the stopped state and restores alert.
		_check(b.command_for(h,"stop"),"%s S restores alert" % label)
		b.step(b.DT)
		_check(not h.hold and not h.stopped,"%s stop flag clears on next tick" % label)
		b.step(1.6)
		_check(h.attacks>attacks and h.pos==anchor,"%s alert resumes in-range attacks" % label)
		# A new attack order after H overrides the strict stop.
		_check(b.command_for(h,"stance"),"%s H again" % label)
		u.pos = anchor+Vector2.RIGHT*420.0
		var before: int = h.attacks
		_check(b.command_for(h,"attack",u.pos,u.id),"%s attack order overrides H" % label)
		b.step(3.0)
		_check(not h.hold and not h.stopped and h.attacks>before and h.pos.x>anchor.x,
			"%s new order pursues enemy" % label)
	return true
