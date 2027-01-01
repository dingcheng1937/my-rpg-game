extends "res://prototypes/controls/squad.gd"
## A single physics clock drives input, release and impact. The view only
## observes these events, so changing frame rate never changes attack speed.

const Core = preload("res://combat/core.gd")
enum Drill { DUMMY, CHASE, SQUAD }
const BOW := {"hp": 120, "reach": 350.0, "point": 0.20, "period": 0.80, "damage": 20}
const BLADE := {"hp": 175, "reach": 60.0, "point": 0.15, "period": 0.65, "damage": 30}
const RAIDER := {"hp": 300, "reach": 49.0, "point": 0.30, "period": 1.05, "damage": 18}
const ARROW_SPEED := 740.0
const CHASE_SPEED := 145.0

signal released(actor: Dictionary)
signal impact(victim: Dictionary, amount: float)
signal cancelled(actor: Dictionary)

# Keep the controls lab's collision and routing, opening the middle for kiting.
class Court extends Course:
	func _layout() -> void:
		for side in [-1, 1]:
			_add(PASS + Vector2(505 * side, -181), 74, "tree")
			_add(PASS + Vector2(443 * side, 205), 63, "rock")
			_add(PASS + Vector2(288 * side, -290), 58, "rock")
			_add(PASS + Vector2(195 * side, 330), 71, "tree")
			_add(PASS + Vector2(708 * side, 54), 62, "tree")

var core := Core.new()
var drill := Drill.DUMMY
var bow := true
var party := 1
var started := false
var result := ""
var arrows: Array[Dictionary] = []
var hits := 0
var damage := 0
var cancels := 0
var elapsed := 0.0


func _init() -> void:
	super(0, Court.new())
	start(Drill.DUMMY, true)


func start(index: int, ranged: bool) -> void:
	drill = index as Drill
	bow = ranged
	party = 3 if drill == Drill.SQUAD else 1
	reset(party * 2)
	arrows.clear()
	started = false
	result = ""
	hits = 0
	damage = 0
	cancels = 0
	elapsed = 0.0
	for u in units:
		var enemy: bool = u.id >= party
		var row: int = u.id % party
		var dummy := enemy and drill == Drill.DUMMY
		var archer := not enemy and (row == 0 if party == 3 else bow)
		var stats := RAIDER if enemy else (BOW if archer else BLADE)
		var offset := Vector2(160 if drill == Drill.DUMMY else 202, 0)
		if party == 3: offset = [Vector2(266, 0), Vector2(192, -63), Vector2(192, 63)][row]
		if not enemy: offset.x = -offset.x
		u.team = int(enemy)
		u.pos = Course.PASS + offset
		u.goal = u.pos
		u.dir = Vector2.LEFT if enemy else Vector2.RIGHT
		u.name = "木桩" if dummy else ("追兵" if enemy else ("弓手" if archer else "剑士"))
		u.hp = 600 if dummy else stats.hp
		# The pursuit drill should reward dodging a swing, even at the same DPS.
		if enemy and drill == Drill.CHASE: u.hp = 240
		u.merge({
			"max_hp": u.hp, "stats": stats, "bow": archer, "dummy": dummy,
			"intent": "idle", "target": -1, "mark": u.pos, "retry": 0.0,
			"windup": 0.0, "timer": 0.0, "swing": 0.0, "flash": 0.0, "fallen": 0.0,
			"shots": 0, "last_release": -1.0, "gap": 0.0
		})


func friendly(i: int) -> bool:
	return i >= 0 and i < party and units[i].hp > 0


func targetable(u: Dictionary, id: int) -> bool:
	return id >= 0 and id < units.size() and units[id].team != u.team and units[id].hp > 0


func attack(selection: Array[int], target: int, append := false) -> void:
	for i in selection:
		if not friendly(i) or not targetable(units[i], target): continue
		queue.issue(self, units[i], {"action": "attack", "point": units[target].pos, "target": target}, append, false)


func _interrupt(u: Dictionary) -> void:
	if u.windup > 0.0 and u.team == 0:
		cancels += 1
		cancelled.emit(u)
	u.windup = 0.0
	u.swing = 0.0


func command_for(u: Dictionary, action: String, point: Vector2, target: int) -> bool:
	if result != "" or u.hp <= 0 or u.team != 0: return false
	if action == "attack":
		if not targetable(u, target): return false
		# Repeated clicks on the same target never restart the current swing.
		if u.target == target:
			u.intent = "attack"
			return true
		_rest(u)
		u.order = "attack"
	elif not super.command_for(u, "move", point, -1):
		return false
	_interrupt(u)
	u.intent = action
	u.target = target
	u.mark = point
	u.retry = 0.0
	started = true
	return true


func stop(selection: Array[int]) -> void:
	super.stop(selection)
	for i in selection:
		var u := units[i]
		_interrupt(u)
		u.target = -1
		u.intent = "stop"


func _nearest(u: Dictionary, radius: float) -> int:
	var found := -1
	var best := radius * radius
	for other in units:
		if not targetable(u, other.id): continue
		var d: float = u.pos.distance_squared_to(other.pos)
		if d > best: continue
		found = other.id
		best = d
	return found


func step(dt: float) -> void:
	if not started: return
	for u in units:
		u.swing = maxf(0.0, u.swing - dt)
		u.flash = maxf(0.0, u.flash - dt)
		if u.hp <= 0: u.fallen += dt
	if result != "": return
	elapsed += dt
	_fly(dt)
	for u in units:
		u.timer = maxf(0.0, u.timer - dt)
		u.retry = maxf(0.0, u.retry - dt)
		if u.hp > 0 and not u.dummy: _act(u, dt)
	queue.advance(self)
	if drill != Drill.DUMMY and not _in_flight():
		if not units.any(func(u): return u.team == 0 and u.hp > 0): result = "lost"
		elif not _enemies_remaining(): result = "won"
		if result != "":
			for u in units:
				queue.clear(u.id)
				_rest(u)
				u.windup = 0.0
				u.target = -1


func _enemies_remaining() -> bool:
	return units.any(func(u): return u.team == 1 and u.hp > 0)


func _in_flight() -> bool:
	return not arrows.is_empty()


func _act(u: Dictionary, dt: float) -> void:
	if u.intent == "stop": return
	if u.intent == "move":
		_advance(u, dt)
		if u.order == "idle": u.intent = "idle"
		return
	if u.target != -1 and not targetable(u, u.target):
		_interrupt(u)
		_rest(u)
		u.target = -1
		if u.intent == "attack": u.intent = "idle"
		if not queue.plans_for(u.id).is_empty() and u.intent == "idle": return

	if u.target == -1:
		if u.team != 0:
			u.target = _nearest(u, INF)
		elif u.intent == "attack_move":
			u.target = _nearest(u, maxf(215.0, u.stats.reach))
		elif drill != Drill.DUMMY:
			u.target = _nearest(u, u.stats.reach)
		if u.target != -1:
			_rest(u)
			u.order = "attack"
			u.retry = 0.0
		elif u.intent == "attack_move":
			# Return to the original ground order when a target dies.
			if u.order != "move" and not _route(u, _vacant(u.mark, u, false)):
				u.intent = "idle"
				return
			_advance(u, dt)
			if u.order == "idle": u.intent = "idle"
			return
		else: return

	var foe := units[u.target]
	if not _in_reach(u, foe) or (u.order == "move" and _crowded(u)):
		# A swordsman can take a normal pursuit step during a swing. Only
		# keep the windup if that step actually restores contact this tick.
		var follow: bool = u.windup > 0.0 and u.team == 0 and not u.bow
		_pursue(u, foe, dt, follow)
		if not follow or not _in_reach(u, foe) or _crowded(u):
			_interrupt(u)
			return
	if u.order == "move": _rest(u)
	u.order = "attack"
	var angle: float = u.dir.angle_to(foe.pos - u.pos)
	u.dir = u.dir.rotated(clampf(angle, -TURN * dt, TURN * dt)).normalized()
	if absf(angle) > TURN * dt or u.timer > Core.TICK_EPS: return
	# The release starts recovery. Moving cancels the pose, never this timer.
	if Core.attack(u, dt, u.stats.point, u.stats.period, 1.0 - Core.TICK_EPS, true):
		_release(u, foe)


func _in_reach(u: Dictionary, foe: Dictionary) -> bool:
	return u.pos.distance_to(foe.pos) <= u.stats.reach and course.clear(u.pos, foe.pos, PackedVector2Array())


func _crowded(u: Dictionary) -> bool:
	for other in units:
		if other.team == u.team and other.id != u.id and other.order == "attack" and other.hp > 0:
			if u.pos.distance_to(other.pos) < STOP_SPACING - 0.01: return true
	return false


func _pursue(u: Dictionary, foe: Dictionary, dt: float, follow: bool) -> void:
	# Fan out around the target, reserving only the final strike positions.
	if u.retry <= 0.0 or u.order != "move":
		var approach: Vector2 = foe.pos.direction_to(u.pos)
		# Aim just inside blade reach during a swing. Seeking a deeper slot
		# in a crowd can turn a one-pixel correction into a long detour.
		var radius: float = u.stats.reach - 0.01 if follow else minf(48, u.stats.reach * 0.82)
		var slot := _vacant(foe.pos, u, false)
		for side in [0, 1, -1, 2, -2, 3, -3, 4]:
			var p: Vector2 = foe.pos + approach.rotated(side * PI / 4) * radius
			if course.project(p, u.pos) == p and _occupant(p, u, true).is_empty():
				slot = p
				break
		if u.order != "move" or u.goal.distance_to(slot) > 8:
			if not _route(u, slot): return
		u.retry = 0.12
	_advance(u, dt * (CHASE_SPEED / SPEED if u.team == 1 else 1.0))
	if u.order == "idle": u.order = "attack"


func _release(u: Dictionary, foe: Dictionary) -> void:
	u.swing = 0.16
	u.shots += 1
	if u.last_release >= 0: u.gap = elapsed - u.last_release
	u.last_release = elapsed
	released.emit(u)
	if u.bow:
		arrows.append({"pos": u.pos, "target": foe.id, "damage": u.stats.damage, "dir": u.dir})
	else:
		_hit(foe, u.stats.damage)
	# A queued follow-up can take the first legal frame after the shot.
	if u.intent == "attack" and not queue.plans_for(u.id).is_empty():
		u.intent = "idle"
		u.target = -1
		_rest(u)


func _fly(dt: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var arrow := arrows[i]
		var target := units[arrow.target]
		if target.hp > 0:
			arrow.dir = arrow.pos.direction_to(target.pos)
			arrow.pos = arrow.pos.move_toward(target.pos, ARROW_SPEED * dt)
			if arrow.pos != target.pos: continue
			_hit(target, arrow.damage)
		arrows.remove_at(i)


func _hit(victim: Dictionary, amount: float) -> void:
	var actual := core.damage(victim, amount)
	victim.flash = 0.13
	if victim.team != 0:
		hits += 1
		damage += int(actual)
	if victim.hp <= 0:
		if victim.dummy: victim.hp = victim.max_hp
		else:
			queue.clear(victim.id)
			_rest(victim)
			victim.target = -1
			victim.windup = 0.0
	impact.emit(victim, actual)
