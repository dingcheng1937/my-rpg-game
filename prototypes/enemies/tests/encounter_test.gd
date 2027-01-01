extends SceneTree

const Field = preload("res://prototypes/enemies/encounter.gd")
const RUSH := Field.Lesson.RUSH
const VOLLEY := Field.Lesson.VOLLEY
const MIXED := Field.Lesson.MIXED
const PINCER := Field.Lesson.PINCER
const DT := 1.0 / 60.0
var b := Field.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	_rush()
	_volley()
	_control()
	_spacing()
	_squad()
	_pincer()
	_reinforcements()
	_duels()
	print("Enemies encounter: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ticks(n: int) -> void:
	for i in n: b.step(DT)


func _begin(lesson: int) -> void:
	b.start(lesson, true)
	b.attack([0], b.party)


func _rush() -> void:
	_ticks(150)
	_check(b.lesson == RUSH and not b.started and b.elapsed == 0, "wait for the first order")
	_begin(RUSH)
	var foe := b.units[1]
	var u := b.units[0]
	var start: Vector2 = foe.pos
	_ticks(60)
	_check(foe.tell > 0 and not foe.rushing and foe.pos == start and u.hp == 120, "one second of warning")
	_ticks(1)
	_check(foe.rushing and foe.tell == 0, "charge committed")
	_ticks(35)
	_check(u.hp == 120 - Field.RUSH_DAMAGE and b.strikes == 1, "one hit per rush")
	_check(absf(foe.pos.distance_to(u.pos) - Field.RUSH_WIDTH) < 0.01, "stop at contact")
	_ticks(25)
	_check(foe.shots == 0 and b.strikes == 1, "no instant follow-up")
	_ticks(32)
	_check(foe.shots == 1 and u.hp == 68, "normal melee resumes")
	_begin(RUSH)
	_ticks(31)
	foe = b.units[1]
	var end: Vector2 = foe.lock
	b.move([0], b.units[0].pos + Vector2.DOWN * 120, false)
	_ticks(75)
	_check(foe.pos == end and b.dodges == 1 and b.units[0].hp == 120, "fixed line and miss")
	_ticks(37)
	_check(foe.pos == end and not foe.walking, "extra recovery on miss")
	_ticks(36)
	_check(foe.pos != end, "pursuit resumes after a miss")


func _volley() -> void:
	_begin(VOLLEY)
	var u := b.units[0]
	var foe := b.units[1]
	_ticks(57)
	var point: Vector2 = foe.lock
	_check(foe.tell > 0 and b.volley.is_empty(), "draw before release")
	_ticks(1)
	_check(b.volley.to == point and b.volley.left == Field.FLIGHT, "shot locks the original point")
	_ticks(23)
	_check(u.hp == 120 and not b.volley.is_empty(), "no early impact")
	_ticks(1)
	_check(u.hp == 120 - Field.SHOT_DAMAGE and b.volley.is_empty() and b.strikes == 1, "impact on tick 24")
	_begin(VOLLEY)
	_ticks(60)
	b.cast(Field.Spell.BLINK, b.units[0].pos + Vector2.DOWN * 130)
	_ticks(24)
	_check(b.dodges == 1 and b.units[0].hp == 120, "blink after release dodges the shot")
	_begin(VOLLEY)
	_ticks(60)
	b._hit(b.units[1], 999)
	_ticks(10)
	_check(b.result == "" and not b.volley.is_empty(), "wait for the dead shooter's arrow")
	_ticks(12)
	_check(b.result == "won" and b.units[0].hp == 88, "posthumous shot still lands")
	_begin(VOLLEY)
	_ticks(30)
	b._hit(b.units[1], 999)
	_ticks(65)
	_check(b.result == "won" and b.strikes == 0 and b.volley.is_empty(), "death before release cancels")


func _control() -> void:
	for lesson in [RUSH, VOLLEY]:
		_begin(lesson)
		_ticks(12)
		b.cast(Field.Spell.HOOK, b.units[1].pos)
		_ticks(40)
		_check(b.hook.victim == 1 and b.interrupts == 1 and b.units[1].tell == 0, "hook interrupts once")
		_ticks(36)
		_check(b.interrupts == 1 and b.strikes == 0 and b.units[0].hp == 120, "no ghost attack on landing")
		_begin(lesson)
		_ticks(18)
		b.cast(Field.Spell.WELL, b.units[1].pos)
		_ticks(66)
		_check(b.interrupts == 1 and b.strikes == 0 and b.trapped(b.units[1]), "well cancels a tell exactly once")
	_begin(RUSH)
	_ticks(55)
	b.cast(Field.Spell.HOOK, b.units[1].pos)
	_ticks(27)
	_check(b.catches == 1 and b.interrupts == 1 and not b.units[1].rushing, "hook stops a moving charger")
	_begin(VOLLEY)
	_ticks(46)
	b.cast(Field.Spell.WELL, b.units[1].pos)
	_ticks(40)
	_check(b.trapped(b.units[1]) and b.strikes == 1 and b.interrupts == 0, "control cannot recall a fired volley")


func _spacing() -> void:
	_begin(VOLLEY)
	b.stop([0])
	var u := b.units[0]
	var foe := b.units[1]
	u.pos = foe.pos + Vector2.LEFT * 112
	var origin: Vector2 = foe.pos
	_ticks(60)
	_check(foe.pos == origin, "shooter holds while aiming")
	_ticks(60)
	_check(foe.pos.distance_to(u.pos) > 185 and foe.pos != origin, "shooter backs off between shots")
	_ticks(20)
	_check(foe.tell > 0, "retreat never starves the next shot")
	_begin(RUSH)
	b.stop([0])
	var rock: Dictionary = b.course.obstacles[0]
	b.units[0].pos = rock.pos + Vector2.LEFT * 132
	b.units[1].pos = rock.pos + Vector2.RIGHT * 132
	_ticks(3)
	_check(b.units[1].tell == 0 and b.units[1].order == "move", "route around cover before charging")
	_begin(RUSH)
	b.stop([0])
	foe = b.units[1]
	b.units[0].pos = rock.pos + Vector2.RIGHT * 110
	foe.pos = rock.pos + Vector2.RIGHT * 330
	_ticks(1)
	_check(foe.tell > 0 and foe.lock.x >= rock.pos.x + rock.radius + Field.Course.FOOT, "warning ends before terrain")
	b.cast(Field.Spell.BLINK, b.units[0].pos + Vector2.DOWN * 150)
	_ticks(90)
	_check(b.dodges == 1 and foe.pos == foe.lock and b.course.project(foe.pos, foe.pos) == foe.pos, "no rush into rock")
	_begin(RUSH)
	b.stop([0])
	b.units[0].pos = Vector2(82, 454)
	b.units[1].pos = Vector2(373, 454)
	_ticks(2)
	_check(b.units[1].tell > 0 and b.units[1].lock.x >= Field.Course.LIMITS.position.x, "warning stops at rim")


func _squad() -> void:
	_begin(MIXED)
	_ticks(42)
	_check(b.units[3].bow and b.units[3].target == 0 and not b.units[4].bow, "protected shooter pressures archer")
	_check(b.units[4].tell > 0 and b.units[5].tell > b.units[4].tell, "staggered charges")
	_begin(MIXED)
	b.stop([0,1,2])
	b.units[3].recover = 10.0
	b.units[5].recover = 10.0
	_ticks(1)
	var foe := b.units[4]
	_check(foe.target == 1, "mark the upper swordsman")
	b.units[2].pos = foe.pos + Vector2.LEFT * 163
	_ticks(86)
	_check(b.units[2].hp == 175 - Field.RUSH_DAMAGE and b.units[1].hp == 175 and b.strikes == 1, "first body shields the target")
	_begin(MIXED)
	b.stop([0,1,2])
	b.units[4].recover = 10.0
	b.units[5].recover = 10.0
	_ticks(104)
	_check(not b.volley.is_empty(), "one shot in the air")
	var center: Vector2 = b.volley.to
	b.units[1].pos = center + Vector2.DOWN * Field.BLAST
	b.units[2].pos = center + Vector2.UP * (Field.BLAST + 0.1)
	_ticks(28)
	_check(b.units[0].hp == 88 and b.units[1].hp == 143 and b.units[2].hp == 175, "circle uses feet, including edge")
	_check(b.strikes == 1, "one special counted even with two victims")
	b.start(RUSH, true)
	_check(b.volley.is_empty() and b.dodges + b.strikes + b.interrupts == 0 and not b.started, "full reset")


func _pincer() -> void:
	b.start(PINCER, true)
	_ticks(240)
	_check(not b.started and b.flank_remaining() == 3.0 and b.party == 3, "no countdown before orders")
	_check(b.units.size() == 4 and not b.units[3].bow, "only the front charger is present")
	_check(not b.targetable(b.units[0], 4) and b.first_contact(Field.NORTH[0], Field.NORTH[1]) == -1,
			"reserves cannot be targeted or intercept a hook")
	b.attack([0, 1, 2], 3)
	_ticks(179)
	_check(b.units[3].hp <= 0 and b.result == "" and b.units.size() == 4, "clearing the front is not victory")
	_check(is_equal_approx(b.flank_remaining(), DT), "one tick before reinforcements")
	var hp: float = b.units[2].hp
	_ticks(1)
	_check(b.units.size() == 6 and b.flank_remaining() == 0 and b.units[2].hp == hp and hp < 175,
			"reinforcements at three seconds do not heal the squad")
	var charger := b.units[4]
	var shooter := b.units[5]
	_check(charger.id == 4 and not charger.bow and charger.tell == Field.RUSH_TIME, "full charge warning")
	_check(shooter.id == 5 and shooter.bow and shooter.tell == Field.DRAW_TIME, "full volley warning")
	_check(charger.pos == Field.NORTH[0] and shooter.pos == Field.NORTH[1], "arrive on the two marked spots")
	_ticks(58)
	_check(not b.volley.is_empty(), "the reinforcement can loose an arrow")
	b._hit(charger, 999)
	b._hit(shooter, 999)
	_ticks(1)
	_check(b.result == "", "clearing the flank waits for the arrow")
	_ticks(30)
	_check(b.result == "won" and b.units.size() == 6, "one deployment, then victory")


func _reinforcements() -> void:
	b.start(PINCER, true)
	b.cast(Field.Spell.WELL, b.units[3].pos)
	_ticks(179)
	_check(b.units[3].hp > 0 and b.units.size() == 4, "casting also starts the clock")
	for i in 2:
		b.units[i + 1].pos = Field.NORTH[i]
	_ticks(1)
	_check(b.units.size() == 6 and not b.ready(Field.Spell.WELL), "do not wait for a kill or reset cooldowns")
	for i in [4, 5]:
		var u := b.units[i]
		_check(u.pos.y < Field.Course.PASS.y and b.course.project(u.pos, u.pos) == u.pos
				and b.units.all(func(v): return v.id == i or u.pos.distance_to(v.pos) >= Field.Course.CONTACT),
				"an occupied entry shifts to open ground on the same flank")
	b.start(PINCER, true)
	b.move([0], Field.NORTH[0], false)
	_ticks(100)
	_check(b.units[0].pos == Field.NORTH[0] and b.flank_remaining() > 0, "movement can cross a reserved spot")
	for i in b.party: b._hit(b.units[i], 999)
	_ticks(150)
	_check(b.result == "lost" and b.units.size() == 4 and b.flank_remaining() == 0, "defeat cancels the ambush")
	_begin(PINCER)
	_ticks(150)
	_begin(MIXED)
	_ticks(200)
	_check(b.units.size() == 6 and b.units[3].bow and b.flank_remaining() == 0, "leaving cancels the old timer")


func _duels() -> void:
	for lesson in [RUSH, VOLLEY]:
		_begin(lesson)
		_ticks(900)
		_check(b.result == "lost" and b.strikes > 0, "standing still loses")
		_begin(lesson)
		_ticks(48)
		b.cast(Field.Spell.BLINK, b.units[0].pos + Vector2.DOWN * 128)
		_ticks(900)
		_check(b.result == "won" and b.dodges > 0 and b.units[0].hp > 0, "a timed sidestep turns the duel")
