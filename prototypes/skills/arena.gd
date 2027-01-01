extends "res://prototypes/combat/battle.gd"
## Only the archer casts. Orders, arrows and attack clocks stay in the combat lab.

enum Spell { HOOK, BLINK, WELL }
const NAMES := ["铁索飞钩", "闪烁", "引力黑洞"]
const WINDUP := [0.20, 0.10, 0.25]
const COOLDOWN := [3.0, 3.5, 6.0]
const REACH := [620.0, 260.0, 490.0]
const HOOK_SPEED := 720.0
const CATCH := 23.0
const RADIUS := 128.0
const CHANNEL := 2.0
const PULSE := 0.4

signal effect(kind: String, at: Vector2)

var cooldowns := [0.0, 0.0, 0.0]
var casting := -1
var cast_left := 0.0
var aim := Vector2.ZERO
var hook := {}
var well_left := 0.0
var well_center := Vector2.ZERO
var _pulse_left := 0.0
var attempts := 0
var catches := 0
var moving_post := false
var _post_home := Vector2.ZERO
var _post_reset := 0.0


func start(index: int, _ranged: bool) -> void:
	super.start(index, true)
	cooldowns.fill(0.0)
	casting = -1
	cast_left = 0.0
	hook.clear()
	well_left = 0.0
	attempts = 0
	catches = 0
	moving_post = false
	_post_reset = 0.0
	if drill == Drill.DUMMY:
		_post_home = units[1].pos + Vector2.RIGHT * 80
		units[1].pos = _post_home
		units[1].goal = _post_home


func ready(slot: int) -> bool:
	return slot >= 0 and slot < NAMES.size() and friendly(0) and result == "" \
		and cooldowns[slot] <= Core.TICK_EPS and (slot != Spell.HOOK or hook.is_empty())


func cast(slot: int, point: Vector2, append := false) -> bool:
	if not ready(slot): return false
	return queue.issue(self, units[0], {"action": "spell", "point": point, "target": slot}, append, false)


func command_for(u: Dictionary, action: String, point: Vector2, target: int) -> bool:
	if action == "spell":
		if u.id != 0 or not ready(target): return false
		if target == Spell.HOOK and u.pos.distance_to(point) < 1: return false
		if target == Spell.BLINK and blink_end(point) == u.pos: return false
		_break_spell()
		_interrupt(u)
		_rest(u)
		# Supersede a walk, but keep a live attack target for the follow-up.
		if u.intent == "move": u.intent = "idle"
		u.order = "cast"
		aim = point
		casting = target
		cast_left = WINDUP[target]
		started = true
		return true
	if not super.command_for(u, action, point, target): return false
	if u.id == 0:
		_break_spell()
		if u.order == "cast": u.order = "attack"
	return true


func stop(selection: Array[int]) -> void:
	if 0 in selection: _break_spell()
	super.stop(selection)


func _break_spell() -> void:
	if casting != -1: notice.emit("已取消施法，技能仍可用")
	if well_left > 0: effect.emit("close", well_center)
	casting = -1
	cast_left = 0.0
	well_left = 0.0


func _resume() -> void:
	var u := units[0]
	_rest(u)
	if not queue.plans_for(0).is_empty():
		u.intent = "idle"
		u.target = -1
	elif targetable(u, u.target):
		u.order = "attack"


func blink_end(point: Vector2) -> Vector2:
	var u := units[0]
	var origin: Vector2 = u.pos
	var landing := origin.move_toward(point, REACH[Spell.BLINK])
	# Blink can cross terrain, but may never finish inside a rock or a unit.
	while origin.distance_to(landing) > 2.0:
		if course.project(landing, origin) == landing and _occupant(landing, u, true).is_empty():
			return landing
		landing = landing.move_toward(origin, 2.0)
	return origin


func well_end(point: Vector2) -> Vector2:
	var p: Vector2 = units[0].pos
	return p.move_toward(point.clamp(Course.LIMITS.position, Course.LIMITS.end), REACH[Spell.WELL])


func step(dt: float) -> void:
	if started and result == "":
		Core.tick_cooldowns(cooldowns, dt)
		if drill == Drill.DUMMY: _practice(dt)
		if not hook.is_empty(): _chain(dt)
		if well_left > 0: _channel(dt)
	super.step(dt)
	if (casting != -1 or well_left > 0) and (not friendly(0) or result != ""):
		_break_spell()
	if result != "": hook.clear()


func _act(u: Dictionary, dt: float) -> void:
	if hook.get("victim", -1) == u.id or trapped(u): return
	if u.id == 0:
		if well_left > 0: return
		if casting != -1:
			var dir: Vector2 = u.pos.direction_to(aim)
			if not dir.is_zero_approx(): u.dir = dir
			cast_left = maxf(0.0, cast_left - dt)
			if cast_left <= Core.TICK_EPS: _launch(u)
			return
	super._act(u, dt)


func _launch(u: Dictionary) -> void:
	var slot := casting
	casting = -1
	var origin: Vector2 = u.pos
	match slot:
		Spell.HOOK:
			hook = {"origin": origin, "pos": origin, "dir": u.dir, "back": false, "victim": -1}
			attempts += 1
			effect.emit("throw", origin)
		Spell.BLINK:
			var p := blink_end(aim)
			if p == origin:
				notice.emit("落点被挡，闪烁仍可用")
				_resume()
				return
			u.pos = p
			effect.emit("depart", origin)
			effect.emit("arrive", p)
		Spell.WELL:
			well_center = well_end(aim)
			well_left = CHANNEL
			_pulse_left = PULSE
			effect.emit("well", well_center)
	cooldowns[slot] = COOLDOWN[slot]
	if slot != Spell.WELL: _resume()


# Segment entry distance determines who intercepts the hook, including allies.
# Test the whole travel step so a fast hook cannot skip through a target.
func first_contact(a: Vector2, end: Vector2) -> int:
	var direction := a.direction_to(end)
	var nearest := INF
	var victim := -1
	for u in units:
		if u.id == 0 or u.hp <= 0: continue
		var delta: Vector2 = u.pos - a
		var side := absf(delta.cross(direction))
		if side > CATCH: continue
		var half_chord := sqrt(maxf(0, CATCH * CATCH - side * side))
		var along := delta.dot(direction)
		var entry := maxf(0.0, along - half_chord)
		if along + half_chord < 0 or entry > a.distance_to(end) or entry >= nearest: continue
		nearest = entry
		victim = u.id
	return victim


func _chain(dt: float) -> void:
	var origin: Vector2 = hook.origin
	var head: Vector2 = hook.pos
	if not hook.back:
		var tip: Vector2 = origin + hook.dir * REACH[Spell.HOOK]
		hook.pos = head.move_toward(tip, HOOK_SPEED * dt)
		var i := first_contact(head, hook.pos)
		if i != -1:
			var victim := units[i]
			hook.back = true
			hook.pos = victim.pos
			catches += 1
			effect.emit("catch", victim.pos)
			if victim.team != 0: _hit(victim, 50)
			if victim.hp > 0:
				hook.victim = i
				_interrupt(victim)
				victim.walking = false
		elif hook.pos == tip:
			hook.back = true
			notice.emit("空钩")
		return

	# The launch point stays fixed even if the archer moves or blinks.
	var i: int = hook.victim
	if i != -1 and units[i].hp <= 0:
		hook.victim = -1
		i = -1
	var end := origin if i == -1 else origin.move_toward(head, 35.0)
	hook.pos = head.move_toward(end, HOOK_SPEED * dt)
	if i != -1: units[i].pos = hook.pos
	if hook.pos != end: return
	if i != -1: _land(units[i])
	hook.clear()


func _land(u: Dictionary) -> void:
	u.pos = _vacant(course.project(u.pos, hook.origin), u, true)
	_rest(u)
	if u.intent == "move" and not _route(u, _vacant(u.mark, u, false)): u.intent = "idle"
	if u.dummy: _post_reset = 0.9
	effect.emit("land", u.pos)
	notice.emit("拉回队友  ·  无伤" if u.team == 0 else "钩中  ·  已拉回")


func trapped(u: Dictionary) -> bool:
	return well_left > 0 and u.team == 1 and u.hp > 0 and u.pos.distance_to(well_center) <= RADIUS


func _channel(dt: float) -> void:
	_pulse_left -= dt
	var pulse := _pulse_left <= Core.TICK_EPS
	if pulse: _pulse_left += PULSE
	for u in units:
		if not trapped(u) or hook.get("victim", -1) == u.id: continue
		_interrupt(u)
		if u.order == "move": _rest(u)
		# The upper and lower raiders keep their lanes as they converge.
		var offset := Vector2.from_angle(-(u.id - party) * TAU / party) * 32 if party > 1 else Vector2.ZERO
		var p: Vector2 = u.pos.move_toward(well_center + offset, 116 * dt)
		if course.clear(u.pos, p, PackedVector2Array()) and _occupant(p, u, false).is_empty(): u.pos = p
		if pulse: _hit(u, 12)
	well_left = maxf(0.0, well_left - dt)
	if well_left <= Core.TICK_EPS:
		well_left = 0.0
		effect.emit("close", well_center)
		_resume()


func _practice(dt: float) -> void:
	if hook.get("victim", -1) == 1: return
	if _post_reset > 0:
		_post_reset = maxf(0.0, _post_reset - dt)
		if _post_reset == 0: units[1].pos = _vacant(_post_home, units[1], false)
	if moving_post and _post_reset == 0 and well_left <= 0:
		var p := _post_home + Vector2.DOWN * sin(elapsed * 1.75) * 98
		if _occupant(p, units[1], false).is_empty(): units[1].pos = p
