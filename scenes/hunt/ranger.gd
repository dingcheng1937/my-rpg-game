extends RefCounted

const Core = preload("res://combat/core.gd")
## The ranger plays at bow range, using a short vault to escape and fire again.
const PORTRAIT := preload("res://Sprites/Actor/Characters/Hunter/Faceset.png")
const BASE := {
	"primary":"agi", "str":17, "str_gain":1.9, "agi":24, "agi_gain":3.1,
	"intel":17, "intel_gain":1.9, "hp":150.0, "mp":0.0, "dmg":18.0,
	"armor":-1.0, "ias":100.0, "regen":0.1, "hp_regen":0.6, "magic_resist":0.25,
	"speed":308.0, "turn_rate":20.0, "attack_range":630.0, "projectile_speed":1650.0,
	"attack_period":1.42, "attack_point":0.25, "backswing":0.15,
}
const BOOK := [
	{"name":"穿林箭","icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png"),
	"target":"direction","windup":0.18,"reach":290.0,"radius":38.0,
	"cost":[50,55,60,65],"cd":[6.0,5.5,5.0,4.5],"power":[85,135,185,235],
	"desc":"向指定方向射出穿透箭，造成物理伤害，额外伤害等于敏捷值。树石会挡箭。"},
	{"name":"逐风步","icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png"),
	"target":"ground","windup":0.10,"reach":155.0,"radius":86.0,
	"cost":[45,45,45,45],"cd":[11.0,10.0,9.0,8.0],"power":[45,75,105,135],
	"desc":"震晕起点附近敌人 0.7 秒，闪至指定位置并重置普攻。可越过树石。"},
	{"name":"连珠","icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png"),
	"target":"passive","windup":0.0,"reach":0.0,"radius":0.0,
	"cost":[0,0,0,0],"cd":[0.0,0.0,0.0,0.0],"power":[35,65,95,125],
	"desc":"每射出第三箭附加物理伤害。前两箭可射向不同敌人，技能不消耗蓄力。"},
	{"name":"猎星矢","icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png"),
	"target":"enemy","windup":0.25,"reach":285.0,"radius":100.0,
	"cost":[95,130,165],"cd":[38.0,32.0,26.0],"power":[250,380,510],
	"desc":"点选敌人，引爆箭矢造成范围物理伤害并震晕 1 秒。神杖增加 120 伤害和 35 范围。"},
]


static func radius(b, slot: int) -> float:
	return BOOK[slot].radius + (35.0 if slot == 3 and b.loadout.stats.scepter else 0.0)


## Use the same ray for preview, collision and the arrow trace. A ray can miss
## a tree while a target at the edge of its width remains behind that tree.
static func arrow_tip(b, direction: Vector2) -> Vector2:
	return b.EnemyAI.lane_end(b, b.hero.pos, direction, BOOK[0].reach, 0.0)


static func release(b, slot: int) -> void:
	var h: Dictionary = b.hero
	var origin: Vector2 = h.pos
	var index: int = b.skill_id(slot) - 8
	var radius_px := radius(b, index)
	var damage: float = b.power(slot) * (1.0 + b.loadout.stats.spell)
	var end: Vector2 = h.aim
	match index:
		0:
			end = arrow_tip(b, h.dir)
			b.cue.emit("pierce", origin, end, radius_px)
		1:
			b.cue.emit("vault", origin, end, radius_px)
			h.pos = end
			h.timer = 0.0
		3:
			b.cue.emit("starshot", origin, end, radius_px)
	var total := 0.0
	for u in b.enemies:
		if u.hp <= 0 or u.get("item_invulnerable", false): continue
		if index == 0:
			var nearest := Geometry2D.get_closest_point_to_segment(u.pos, origin, end)
			if nearest.distance_to(u.pos) > radius_px or b.is_blocked(origin, u.pos): continue
		else:
			var center := origin if index == 1 else end
			if center.distance_to(u.pos) > radius_px: continue
			b.stun_enemy(u, 0.7 if index == 1 else 1.0)
		total += b.deal(u, damage, "physical")
	if b.loadout.stats.spell_leech > 0:
		Core.restore(h, total * b.loadout.stats.spell_leech)
