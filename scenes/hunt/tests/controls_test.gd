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
	b.start()
	return b


func _move_during_attack(role: int) -> void:
	var b = _start(role)
	var h: Dictionary = b.hero
	var u: Dictionary = b.enemies[0]
	var pos: Vector2 = h.pos
	b.pursue(u.id)
	b.step(0.05)
	b.move_to(pos+Vector2(0,240))
	b.step(0.4)
	_check(not h.has("released_at") and u.hp==u.max_hp and b.bolts.is_empty(),"early movement cancels without a swing")
	b = _start(role)
	h = b.hero
	u = b.enemies[0]
	b.pursue(u.id)
	b.step(b.loadout.stats.attack_point-0.06)
	_check(b._shot_committed(), "inside walk grace period")
	b.move_to(pos+Vector2(0,180))
	b.step(b.DT)
	_check(h.pos.y>pos.y and not h.has("released_at"),"walk now, preserve original release time")
	b.move_to(pos+Vector2(0,200))
	b.step(0.1)
	_check(h.timer>0 and b.moving and not b.chasing and h.released_at>=b.loadout.stats.attack_point-b.EPS, "movement releases shot once")
	b.step(0.35)
	_check(u.hp<u.max_hp and b.bolts.is_empty(),"moving attack actually lands")
	b = _start(role)
	b.pursue(b.enemies[0].id)
	b.step(b.loadout.stats.attack_point-0.06)
	b.stop()
	b.step(0.08)
	_check(not b.hero.has("released_at"),"S cancels even in final frames")


func _cast_then_walk(role: int) -> void:
	var b = _start(role)
	var h: Dictionary = b.hero
	var start: Vector2 = h.pos
	var mp: float = h.mp
	b.pursue(b.enemies[0].id)
	_check(b.cast_at(0,start+Vector2.RIGHT*100),"cast Q")
	b.pursue(b.enemies[0].id)
	_check(h.cast=="q","repeat chase does not eat Q")
	var t: float = h.cast_time
	b.step(t-0.06)
	b.move_to(start+Vector2.DOWN*120)
	b.step(b.DT)
	_check(h.pos.y>start.y and h.mp==mp and h.cd[0]==0, "walk before paying cost")
	b.step(0.1)
	_check(h.cd[0]>0 and h.mp<mp and b.moving and not b.chasing, "finish Q in motion")
	_check(h.recovery<=0.08,"no long backswing lock")
	b = _start(role)
	b.cast_at(0,start+Vector2.RIGHT*90)
	b.move_to(start+Vector2.UP*120)
	b.step(0.4)
	_check(b.hero.cd[0]==0 and b.hero.mp==mp,"early cancel costs nothing")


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
	_check(b.cast_at(0,aim) and not b.queued_cast.is_empty(),"finish committed attack before skill")
	b.step(0.5)
	_check(b.hero.timer>0 and b.hero.cd[0]>0,"both auto and skill released")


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
