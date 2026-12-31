extends RefCounted
## One instance per battle. Actors retain their state, clock and random stream.
## No scene or content references. Adapters own targeting and effect eligibility.
signal hit(target, amount: float)
signal killed(target)
signal released(actor, slot: int, cost: float)

# A direct division and a reciprocal multiplication do not round identically.
# Keep the original operation order even when both accept positive armor.
enum Mitigation { RAW, ARMOR, SIGNED_ARMOR, RESISTANCE }
const ARMOR_FACTOR := 0.06
const NEGATIVE_BASE := 0.94
const TICK_EPS := 0.000001


static func armor_divisor(armor: float) -> float:
	return 1.0 + ARMOR_FACTOR * armor


static func armor_multiplier(armor: float) -> float:
	return 1.0 / armor_divisor(armor) if armor >= 0.0 else 2.0 - pow(NEGATIVE_BASE, -armor)


static func mitigate(amount: float, rule: Mitigation, value: float) -> float:
	match rule:
		Mitigation.ARMOR: return amount / armor_divisor(value)
		Mitigation.SIGNED_ARMOR: return amount * armor_multiplier(value)
		Mitigation.RESISTANCE: return amount * (1.0 - value)
	return amount


# Both Dictionary actors and component adapters expose hp. A dead target
# cannot be hit twice. Synchronous gameplay hooks still run in the caller.
func damage(target, amount: float, rule := Mitigation.RAW, value := 0.0) -> float:
	var before: float = target.hp
	if before <= 0.0: return 0.0
	var actual := minf(before, mitigate(amount, rule, value))
	target.hp = before - actual
	hit.emit(target, actual)
	if target.hp <= 0.0: killed.emit(target)
	return actual


static func restore(actor, amount: float, mana := false) -> void:
	if mana:
		actor.mp = minf(actor.max_mp, actor.mp + amount)
	else:
		actor.hp = minf(actor.max_hp, actor.hp + amount)


# Keep admission separate from payment: queued actions can reserve mana
# and revalidate on release. The caller owns range, targeting and refunds.
static func can_pay(actor, cost: float, reserved := 0.0) -> bool:
	return actor.mp >= cost + reserved


static func spend(actor, cost: float) -> void:
	actor.mp -= cost


# Call after mode-specific validation, at the release frame, never on aim.
func release(actor, cooldowns: Array, slot: int, cost: float, cooldown: float) -> void:
	spend(actor, cost)
	cooldowns[slot] = cooldown
	released.emit(actor, slot, cost)


static func tick_cooldowns(values: Array, dt: float) -> void:
	for i in values.size():
		values[i] = maxf(0.0, values[i] - dt)


static func tick_status(actor: Dictionary, key: String, dt: float) -> void:
	actor[key] = maxf(0.0, actor[key] - dt)


# Some simulations preserve the negative remainder on the release frame.
static func advance_cast(actor: Dictionary, dt: float, epsilon: float, clamp_zero := false) -> bool:
	actor.cast_left -= dt
	if clamp_zero: actor.cast_left = maxf(0.0, actor.cast_left)
	return actor.cast_left <= epsilon


static func extend_status(actor: Dictionary, key: String, duration: float) -> void:
	actor[key] = maxf(actor[key], duration)


# Animation-driven callers can submit an impact directly. Simulated attacks
# advance by the caller's normalized fraction and keep its release threshold.
static func windup(actor: Dictionary, progress: float, threshold := 1.0) -> bool:
	actor.windup = maxf(0.0, actor.windup) + progress
	if actor.windup < threshold: return false
	actor.windup = -1.0
	return true


static func attack(actor: Dictionary, dt: float, point: float, period: float,
		threshold: float, quantized := false, speed := 1.0, tick_epsilon := TICK_EPS) -> bool:
	if not windup(actor, dt * speed / point, threshold): return false
	if quantized:
		var cycle := ceili(period / dt - tick_epsilon)
		actor.timer = (cycle - ceili(point / dt - tick_epsilon) + 1) * dt
	else:
		actor.timer = period - point
	return true


static func roll_damage(rng: RandomNumberGenerator, profile: Dictionary, average: float) -> float:
	var result: float = average - profile.dice * (profile.sides + 1) * 0.5
	for die in profile.dice: result += rng.randi_range(1, profile.sides)
	return result


static func critical(amount: float, roll_percent: float, chance: float, bonus_percent: float) -> float:
	return amount * (1.0 + bonus_percent / 100.0) if roll_percent <= chance else amount
