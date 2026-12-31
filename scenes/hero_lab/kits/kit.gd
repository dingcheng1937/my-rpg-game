extends RefCounted
## Hooks for a single selected hero. Static helpers never retain the field.
const FIRE := Color("ff965c")
const ICE := Color("73dbff")
const NATURE := Color("89d889")
const DARK := Color("cd96ff")
const GOLD := Color("ffd671")
const BLOOD := Color("ff726a")


func start(_f) -> void:
	pass


func commands(_f, _s: Array) -> void:
	pass


func allow(_f, _o: Dictionary) -> bool:
	return true


func cast(_f, o: Dictionary) -> void:
	push_error("Unregistered command " + o.id)


func attack(_f, _source: Dictionary, _v: Dictionary, value: float) -> float:
	return value


func landed(_f, _source: Dictionary, _v: Dictionary, _amount: float) -> void:
	pass


func incoming(_f, _v: Dictionary, value: float, _source: Dictionary, _kind: int) -> float:
	return value


func hit(_f, _v: Dictionary, _value: float, _source: Dictionary, _kind: int, _label: String) -> void:
	pass


func death(_f, _v: Dictionary, _source: Dictionary) -> void:
	pass


func pulse(_f) -> void:
	pass


static func setup(s: Array, types: String, tips: Array) -> void:
	for i in 4:
		s[i].tip = tips[i]
		match types[i]:
			"s":
				s[i].target = "self"
				s[i].reach = 0
			"g": s[i].target = "ground"
			"f":
				s[i].target = "facing"
				s[i].reach = 0
			"a":
				s[i].target = "ally"
				s[i].reach = 0


static func dot(f, u: Dictionary, count: int, interval: float, amount: float, text: String, kind := 0, first := -1.0) -> void:
	f.every(count, interval, func(g):
		if g.alive(u): g.hit(u, amount, text, kind)
	, first)


static func slow(f, u: Dictionary, text: String, time: float, movement: float, attack_speed := 0.0) -> void:
	if not f.has(u, "魔免"):
		f.buff(u, text, time, {"move":-movement, "ias":-attack_speed})


static func drain(u: Dictionary, amount: float) -> float:
	var value := minf(u.mp, amount)
	u.mp -= value
	return value


static func clone(f, label: String, pos: Vector2, duration: float, outgoing: float, taken: float) -> Dictionary:
	var u: Dictionary = f.summon(label, 0, pos, f.hero.max_hp, 1, duration)
	u.base = f.hero.base.duplicate()
	u.hp = f.hero.hp
	u.armor = f.hero.armor
	u.mp = f.hero.mp
	u.max_mp = f.hero.max_mp
	u.level = f.level
	u.code = f.code
	u.auto = true
	u.kind = "幻象"
	f.buff(u, "幻象", duration, {"attack":outgoing - 1.0, "taken":taken - 1.0})
	return u


static func reset_cooldown(f, id: String) -> void:
	f.cooldowns.erase(id)


static func roll(f, percent: float) -> bool:
	return f.random.randf() * 100.0 < percent


static func channel(f, duration: float, count: int, interval: float, effect: Callable, first := -1.0) -> void:
	var token: int = f.state.get("channel_number",0) + 1
	f.state.channel_number = token
	f.state.channel_until = f.clock + duration
	f.every(count, interval, func(g):
		if g.alive(g.hero) and g.state.channel_number == token and not g.disabled(g.hero):
			effect.call(g)
	,first)
