extends "res://prototypes/enemies/encounter.gd"
## One fight. The lab owns orders, tells, projectiles, reserves and adjudication.
## Only expedition fights receive these formations and temporary enhancements.

enum Stage { OUTPOST, CROSSING, ELITE, PASS }
enum Boon { CHAIN, SPRING, NOVA, GUARD, SALVO, EDGE, FEAST, AMBUSH }
const STAGES := ["林间前哨", "渡口混战", "赤旗精锐", "隘口夹击"]
const MAX_HP := [BOW.hp, BLADE.hp, BLADE.hp]
const BOONS := [
	["缚敌索", "飞钩", "钩回敌人后的 3 秒内", "剑士对其每击额外造成 24 伤害"],
	["回春步", "闪烁", "每次成功闪烁", "全体存活队员回复 16 生命"],
	["星陨", "黑洞", "黑洞成形时", "范围内的敌人额外受到 36 伤害"],
	["铁壁", "剑士", "每场战斗开始时", "两名剑士各抵挡首次伤害的 32 点"],
	["连珠", "弓手", "每射出第三支箭", "该箭额外造成 55 伤害"],
	["双刃", "剑士", "两名剑士的普通攻击", "每击额外造成 6 伤害"],
	["战歌", "全队", "每击败一名敌人", "全体存活队员回复 9 生命"],
	["破阵", "全队", "对每名满血敌人的第一击", "额外造成 24 伤害，技能也生效"],
]

signal boon_triggered(id: int, at: Vector2, amount: int)

var stage := Stage.OUTPOST
var boons: Array[int] = []
var total_enemies := 0


func prepare(next: Stage, health: Array[int], talents: Array[int]) -> void:
	stage = next
	boons.assign(talents)
	start(Lesson.PINCER if stage == Stage.PASS else Lesson.MIXED, true)
	for i in party:
		var u := units[i]
		u.hp = health[i]
		u.guard = i > 0 and Boon.GUARD in boons
		if i > 0 and Boon.EDGE in boons:
			u.stats = BLADE.duplicate()
			u.stats.damage += 6
	match stage:
		Stage.OUTPOST:
			# Two staggered charges, without the mixed lesson's back-line shooter.
			units.resize(party + 2)
			var lead := units[party]
			lead.bow = false
			lead.name = "冲锋兵"
			lead.stats = RAIDER
			_place(lead, Course.PASS + Vector2(135, 48))
			_place(units[party + 1], Course.PASS + Vector2(228, -70))
			units[party + 1].next_special = 1.3
			_health(lead, 176)
			_health(units[party + 1], 176)
		Stage.ELITE:
			# A staggered, wide screen: one well cannot cover both flanks.
			_place(units[party], Course.PASS + Vector2(132, 16))
			_place(units[party + 1], Course.PASS + Vector2(28, -152))
			_place(units[party + 2], Course.PASS + Vector2(54, 153))
			units[party].next_special = 0.7
			units[party + 2].next_special = 1.4
			_health(units[party], 234)
		Stage.PASS:
			_health(units[party], 310)
			_health(_reserves[0], 296)
			_health(_reserves[1], 256)
	total_enemies = units.size() + _reserves.size() - party


func _health(u: Dictionary, value: int) -> void:
	u.hp = value
	u.max_hp = value


func _heal_all(amount: int, perk: Boon) -> void:
	for i in party:
		var u := units[i]
		if u.hp <= 0 or u.hp >= u.max_hp: continue
		var restored := mini(amount, u.max_hp - u.hp)
		Core.restore(u, restored)
		boon_triggered.emit(perk, u.pos, restored)


func _hit(victim: Dictionary, amount: float) -> void:
	if victim.hp <= 0: return
	if victim.team == 0 and victim.get("guard", false):
		victim.guard = false
		var blocked := mini(32, int(amount))
		boon_triggered.emit(Boon.GUARD, victim.pos, blocked)
		amount -= blocked
		if amount <= 0: return
	if victim.team == 1 and victim.hp == victim.max_hp and Boon.AMBUSH in boons:
		amount += 24
		boon_triggered.emit(Boon.AMBUSH, victim.pos, 24)
	super._hit(victim, amount)
	if victim.team == 1 and victim.hp <= 0 and Boon.FEAST in boons:
		_heal_all(9, Boon.FEAST)


func _launch(u: Dictionary) -> void:
	var spell := casting
	super._launch(u)
	if spell == Spell.BLINK and cooldowns[spell] > 0 and Boon.SPRING in boons:
		_heal_all(16, Boon.SPRING)
	if spell == Spell.WELL and Boon.NOVA in boons:
		for enemy in units:
			if trapped(enemy):
				boon_triggered.emit(Boon.NOVA, enemy.pos, 36)
				_hit(enemy, 36)


func _land(u: Dictionary) -> void:
	super._land(u)
	if u.team == 1 and Boon.CHAIN in boons:
		u.bound_until = elapsed + 3.0
		boon_triggered.emit(Boon.CHAIN, u.pos, 0)


func _release(u: Dictionary, foe: Dictionary) -> void:
	super._release(u, foe)
	if u.team != 0: return
	if u.bow and Boon.SALVO in boons and u.shots % 3 == 0:
		# Tag the arrow at release, so changing targets never transfers the bonus.
		arrows.back().damage += 55
		boon_triggered.emit(Boon.SALVO, u.pos, 55)
	if not u.bow and foe.hp > 0 and foe.get("bound_until", 0.0) > elapsed:
		_hit(foe, 24)
