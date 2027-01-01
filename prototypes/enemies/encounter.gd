extends "res://prototypes/skills/arena.gd"
## The two duels share the chase arena. Both squad lessons use the same party.
## An enemy commits to a line or a point. Only a new attack can change that aim.

enum Lesson { RUSH, VOLLEY, MIXED, PINCER }
const RUSH_TIME := 1.0
const RUSH_SPEED := 760.0
const RUSH_WIDTH := 30.0 # Center-to-edge distance, including the victim's footprint.
const RUSH_DAMAGE := 34
const DRAW_TIME := 0.95
const FLIGHT := 0.40
const BLAST := 76.0
const SHOT_DAMAGE := 32
const ARCHER := {"hp": 210, "reach": 430.0}
const FLANK_AT := 3.0
const NORTH := [Course.PASS + Vector2(-112, -146), Course.PASS + Vector2(48, -160)]

var lesson := Lesson.RUSH
var volley := {}
var dodges := 0
var interrupts := 0
var strikes := 0
var _reserves: Array[Dictionary] = []


func start(index: int, _ranged: bool) -> void:
	lesson = index as Lesson
	super.start(Drill.SQUAD if lesson in [Lesson.MIXED, Lesson.PINCER] else Drill.CHASE, true)
	_reserves.clear()
	volley.clear()
	dodges = 0
	interrupts = 0
	strikes = 0
	var shooter := party + 2 if lesson == Lesson.PINCER else party
	for i in range(party, units.size()):
		var u := units[i]
		u.bow = i == shooter and lesson != Lesson.RUSH
		u.name = "游弓手" if u.bow else "冲锋兵"
		if u.bow: u.stats = ARCHER
		u.hp = ARCHER.hp if u.bow else 240
		u.max_hp = u.hp
		u.merge({
			"tell": 0.0, "rushing": false, "origin": u.pos, "lock": u.pos,
			"recover": 0.0, "next_special": 0.65 if lesson == Lesson.MIXED and i == party + 2 else 0.0
		})
	if lesson == Lesson.PINCER:
		_place(units[party], Course.PASS + Vector2(100, 0))
		# Keep IDs stable without exposing reserves to targeting, hooks or pathfinding.
		_reserves = units.slice(party + 1)
		units.resize(party + 1)


func _enemies_remaining() -> bool:
	return not _reserves.is_empty() or super._enemies_remaining()


func flank_remaining() -> float:
	return FLANK_AT - elapsed if not _reserves.is_empty() and result == "" else 0.0


func squad_status() -> Dictionary:
	var status := {"alive": 0, "hp": 0, "max_hp": 0}
	for i in party:
		if friendly(i): status.alive += 1
		status.hp += int(units[i].hp)
		status.max_hp += int(units[i].max_hp)
	return status


func _place(u: Dictionary, at: Vector2) -> void:
	u.pos = at
	u.goal = at
	u.mark = at
	u.origin = at
	u.lock = at


func _entry_point(at: Vector2, u: Dictionary) -> Vector2:
	# Leave room to react even if the player has moved onto the warning.
	for offset in [0, -64, 64, -128, 128, -192, 192]:
		var p := at + Vector2(offset, 0)
		if course.project(p, at) != p: continue
		if units.all(func(other): return other.hp <= 0 or p.distance_to(other.pos) >= 64.0):
			return p
	return _vacant(at, u, true)


func _deploy_flank() -> void:
	for i in _reserves.size():
		var u := _reserves[i]
		_place(u, _entry_point(NORTH[i], u))
		u.dir = Vector2.DOWN
		units.append(u)
	_reserves.clear()


func step(dt: float) -> void:
	var fighting := result == ""
	if fighting and started and not _reserves.is_empty() and elapsed + dt >= FLANK_AT - Core.TICK_EPS:
		_deploy_flank()
	super.step(dt)
	if fighting and result != "":
		for i in range(party, units.size()):
			units[i].tell = 0.0
			units[i].rushing = false


func _act(u: Dictionary, dt: float) -> void:
	if u.team == 0:
		super._act(u, dt)
		return
	if hook.get("victim", -1) == u.id or trapped(u):
		_interrupt(u)
		return
	if u.rushing:
		_rush(u, dt)
		return
	if u.tell > 0:
		u.tell = maxf(0.0, u.tell - dt)
		if u.tell <= Core.TICK_EPS:
			u.tell = 0.0
			if u.bow:
				volley = {"from": u.pos, "to": u.lock, "left": FLIGHT}
				effect.emit("loose", u.pos)
				_recover(u, 1.18, 0.20)
			else:
				u.rushing = true
				effect.emit("rush", u.pos)
		return
	if u.recover > elapsed: return
	_choose_target(u)
	if u.target == -1: return
	var foe := units[u.target]
	var distance: float = u.pos.distance_to(foe.pos)
	if u.bow:
		if not _in_reach(u, foe):
			_pursue(u, foe, dt, false)
		elif elapsed >= u.next_special:
			_commit(u, foe)
		else:
			_make_space(u, foe, distance, dt)
	elif elapsed >= u.next_special and u.windup <= 0 and distance >= 118 and distance <= 410 \
			and course.clear(u.pos, foe.pos, PackedVector2Array()):
		_commit(u, foe)
	else:
		super._act(u, dt)


func _choose_target(u: Dictionary) -> void:
	var nearest := _nearest(u, INF)
	if nearest < 0:
		u.target = -1
		_rest(u)
		return
	# In the mixed drill the archer pressures our back line while protected.
	# A swordsman closing the gap draws fire and forces a retreat.
	if u.bow and friendly(0) and u.pos.distance_to(units[nearest].pos) > 195 \
			and u.pos.distance_to(units[0].pos) <= 550:
		nearest = 0
	# A nearby opponent can peel a pursuer away, without alternating targets
	# every frame or restarting a swing when two swordsmen cross.
	if u.target == nearest: return
	if not u.bow and targetable(u, u.target):
		var current: float = u.pos.distance_to(units[u.target].pos)
		if u.windup > 0 or current <= u.pos.distance_to(units[nearest].pos) + 72: return
	_rest(u)
	u.target = nearest
	u.retry = 0.0


func _commit(u: Dictionary, foe: Dictionary) -> void:
	_rest(u)
	u.order = "aim"
	u.origin = u.pos
	u.dir = u.pos.direction_to(foe.pos)
	u.tell = DRAW_TIME if u.bow else RUSH_TIME
	u.lock = foe.pos
	if not u.bow:
		# Clip the short run-out to terrain before drawing the warning.
		var end: Vector2 = foe.pos + u.dir * 72
		while end != foe.pos and (end != end.clamp(Course.LIMITS.position, Course.LIMITS.end) \
				or not course.clear(u.pos, end, PackedVector2Array())):
			end = end.move_toward(foe.pos, 3)
		u.lock = end
	effect.emit("aim" if u.bow else "brace", u.pos)


func _recover(u: Dictionary, cooldown: float, pause: float) -> void:
	_rest(u)
	u.rushing = false
	u.tell = 0.0
	u.next_special = elapsed + cooldown
	u.recover = elapsed + pause
	u.retry = 0.0


func _interrupt(u: Dictionary) -> void:
	super._interrupt(u)
	if u.team == 1 and (u.tell > 0 or u.rushing):
		_recover(u, 2.15, 0.7)
		interrupts += 1
		effect.emit("broken", u.pos)


func _hit(victim: Dictionary, amount: float) -> void:
	super._hit(victim, amount)
	if victim.team == 1 and victim.hp <= 0:
		victim.tell = 0.0
		victim.rushing = false


func _rush(u: Dictionary, dt: float) -> void:
	# Sweep each step and stop at the first teammate in the path, even if the
	# original target left or died. The charger never passes through a player.
	var a: Vector2 = u.pos
	var end: Vector2 = a.move_toward(u.lock, RUSH_SPEED * dt)
	var distance := a.distance_to(end)
	var victim := -1
	for i in party:
		if not friendly(i): continue
		var delta: Vector2 = units[i].pos - a
		var side := absf(delta.cross(u.dir))
		if side > RUSH_WIDTH: continue
		var half := sqrt(maxf(0, RUSH_WIDTH * RUSH_WIDTH - side * side))
		var along := delta.dot(u.dir)
		if along + half < 0 or along - half > distance: continue
		distance = maxf(0, along - half)
		victim = i
	u.pos = end if victim == -1 else a + u.dir * distance
	u.distance += distance
	u.walking = true
	if victim == -1 and end != u.lock: return
	if victim != -1:
		u.swing = 0.16
		_hit(units[victim], RUSH_DAMAGE)
	_score(victim != -1, u.pos)
	_recover(u, 3.5, 0.58 if victim != -1 else 1.0)


func _make_space(u: Dictionary, foe: Dictionary, distance: float, dt: float) -> void:
	# Back off only between shots. Try a side step near a tree or the rim,
	# then hold ground if cornered. Drawing always takes priority over retreat.
	if distance > 265 or (distance >= 195 and u.order != "move"):
		_rest(u)
		u.dir = u.pos.direction_to(foe.pos)
		return
	if u.retry <= 0:
		var away: Vector2 = foe.pos.direction_to(u.pos)
		for side in [0, 1, -1, 2, -2]:
			var p: Vector2 = course.project(u.pos + away.rotated(side * 0.68) * 122, u.pos)
			if p.distance_to(foe.pos) <= distance + 12: continue
			if course.clear(u.pos, p, PackedVector2Array()) and _occupant(p, u, true).is_empty() and _route(u, p): break
		u.retry = 0.2
	if u.order == "move": _advance(u, dt * CHASE_SPEED / SPEED)


func _in_flight() -> bool:
	return not volley.is_empty() or super._in_flight()


func _fly(dt: float) -> void:
	super._fly(dt)
	# Once loose, the arrows land even if their shooter is hooked or killed.
	if volley.is_empty(): return
	volley.left -= dt
	if volley.left > Core.TICK_EPS: return
	var point: Vector2 = volley.to
	volley.clear()
	var landed := false
	for i in party:
		if friendly(i) and units[i].pos.distance_to(point) <= BLAST:
			_hit(units[i], SHOT_DAMAGE)
			landed = true
	effect.emit("rain", point)
	_score(landed, point)


func _score(landed: bool, at: Vector2) -> void:
	if landed:
		strikes += 1
	else:
		dodges += 1
		effect.emit("evaded", at)
