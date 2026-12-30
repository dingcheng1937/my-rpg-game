extends SceneTree
## Deterministic command timing at the same 60 Hz step used by the main scene.
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for role in 3:
		_move_during_attack(role)
		_cast_then_walk(role)
		_buffer(role)
	_attack_orders()
	# Give the audio server time to retire the autoload's title track.
	await create_timer(0.45).timeout
	print("Hunt controls: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		push_error(label)
		failures += 1


func _start(role: int):
	var run := Run.new()
	run.set_hero(role)
	run.claim(18,3)
	run.claim(36,2)
	run.upgrade(0)
	run.gain_xp(run.Lane.EXPERIENCE.total_xp[1])
	run.upgrade(1)
	var b := Battle.new(run,80)
	b.obstacles.clear()
	for u in b.enemies:
		u.stun = 10.0
		u.hp = 2000.0
		u.max_hp = 2000.0
	b.enemies[0].pos = b.hero.pos+Vector2(60,0)
	b.hero.dir = Vector2.RIGHT
	b.start()
	return b


func _move_during_attack(role: int) -> void:
	# Orders one tick before release must not create a hit. The same order
	# one tick later must leave a released projectile (or melee hit) intact.
	for before in [true,false]:
		var b = _start(role)
		var h: Dictionary = b.hero
		var u: Dictionary = b.enemies[0]
		var pos: Vector2 = h.pos
		b.pursue(u.id)
		var frames := ceili(b.loadout.stats.attack_point/b.DT-0.000001)
		b.step((frames-int(before))*b.DT)
		_check(h.has("released_at")!=before, "attack boundary")
		if before: _check(h.windup>0 and u.hp==u.max_hp,"still winding up")
		else: _check(absf(h.released_at-frames*b.DT)<b.EPS,"released on the exact tick")
		b.move_to(pos+Vector2(0,180))
		b.step(b.DT)
		_check(h.pos==pos and h.windup<0 and not b.chasing,"turn before walking, drop target")
		b.step(0.45)
		_check(h.pos.y>pos.y and b.moving,"walk in the new direction")
		_check((u.hp==u.max_hp)==before and b.bolts.is_empty(),"only a released attack lands")
		_check((b.shots==0 if before else b.shots==1),"one attack at most")
	var b = _start(role)
	b.pursue(b.enemies[0].id)
	b.step(b.loadout.stats.attack_point-0.06)
	b.stop()
	b.step(0.8)
	_check(not b.hero.has("released_at"),"S cancels even in final frames and holds position")


func _cast_then_walk(role: int) -> void:
	for before in [true,false]:
		var b = _start(role)
		var h: Dictionary = b.hero
		var start: Vector2 = h.pos
		var mp: float = h.mp
		b.pursue(b.enemies[0].id)
		_check(b.cast_at(0,start+Vector2.RIGHT*100),"cast Q")
		b.pursue(b.enemies[0].id)
		_check(h.cast=="q","repeat chase does not eat Q")
		var frames := ceili(h.cast_time/b.DT-0.000001)
		b.step((frames-int(before))*b.DT)
		_check((h.cast=="q")==before,"cast boundary")
		if not before: _check(is_equal_approx(h.recovery,b.loadout.base.backswing),"configured recovery")
		b.move_to(start+Vector2.DOWN*120)
		b.step(0.35)
		_check(h.pos.y>start.y and b.moving and not b.chasing,"release or cancel then turn and walk")
		_check((h.cd[0]==0 and h.mp==mp) if before else (h.cd[0]>0 and h.mp<mp),"only pay on release")
		_check(h.fired==int(not before),"no moving cast window")


func _buffer(role: int) -> void:
	var b = _start(role)
	var aim: Vector2 = b.hero.pos + Vector2(90,0)
	b.cast_at(0,aim)
	b.step(b.hero.cast_time-0.1)
	_check(not b.cast_at(0,aim),"cannot double-cast the same Q")
	_check(b.cast_at(1,aim) and b.queued_cast.slot==1 and b.hero.cast=="q","W queued behind Q")
	b.step(0.65)
	_check(b.queued_cast.is_empty() and b.hero.cd[0]>0 and b.hero.cd[1]>0,"two separate releases")
	b = _start(role)
	b.cast_at(0,aim)
	b.step(b.hero.cast_time-0.1)
	b.cast_at(1,aim)
	b.stop()
	b.step(0.7)
	_check(b.hero.cd[0]==0 and b.hero.cd[1]==0 and b.queued_cast.is_empty(), "S clears buffered W")
	b = _start(role)
	b.hero.cd[0] = 0.15
	_check(b.cast_at(0,aim) and not b.queued_cast.is_empty(),"buffer during end of cooldown")
	b.step(0.6)
	_check(b.hero.cd[0]>1.0, "cooldown buffered skill fired")
	b = _start(role)
	b.pursue(b.enemies[0].id)
	b.step(b.loadout.stats.attack_point-0.06)
	_check(b.cast_at(0,aim) and b.queued_cast.is_empty(),"a new cast cancels an unreleased attack")
	b.step(ceili(b.hero.cast_time/b.DT-0.000001)*b.DT)
	_check(b.shots==0 and b.hero.cd[0]>0,"only the skill was released")
	b.step((ceili(b.loadout.stats.attack_point/b.DT-0.000001)-1)*b.DT)
	_check(b.shots==0,"attack must restart from the beginning")
	b.step(b.DT)
	_check(b.shots==1,"pursuit resumes after the complete windup")


func _attack_orders() -> void:
	var b = _start(0)
	b.attack_move(b.hero.pos+Vector2.UP*200)
	b.step(0.1)
	_check(b.target_id==b.enemies[0].id and b.chasing,"A ground acquires an in-range enemy")
	b.attack_move(b.enemies[1].pos+Vector2.UP*24)
	_check(b.target_id==b.enemies[1].id, "A prefers mouse target")
	b.move_to(b.hero.pos+Vector2.LEFT*300)
	b.step(0.1)
	_check(b.moving and not b.chasing,"ground move cancels pursuit")
