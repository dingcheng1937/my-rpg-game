extends RefCounted

const Core = preload("res://combat/core.gd")
## Values here are in arena pixels. The same book drives targeting and hits.
const HALF_ARC := PI / 3.0
const BOOK := [
	{"name":"弧光斩","icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png"),
	"target":"direction","windup":0.25,"reach":135.0,"radius":0.0,
	"cost":[55,65,75,85],"cd":[6.0,5.5,5.0,4.5],"power":[105,165,225,285],
	"desc":"横扫前方 120° 扇形，对范围内的敌人造成物理伤害。"},
	{"name":"坠星跃","icon":preload("res://Sprites/Ui/Skill Icon/Spell/RockSpike.png"),
	"target":"ground","windup":0.42,"reach":202.0,"radius":88.0,
	"cost":[70,80,90,100],"cd":[11.0,10.0,9.0,8.0],"power":[85,140,195,250],
	"desc":"跃向指定落点，震晕周围敌人 1.4 秒并打断施法。可跃过石柱。"},
	{"name":"饮锋","icon":preload("res://Sprites/Ui/Skill Icon/Spell/Counter.png"),
	"target":"passive","windup":0.0,"reach":0.0,"radius":0.0,
	"cost":[0,0,0,0],"cd":[0.0,0.0,0.0,0.0],"power":[5,8,11,14],
	"desc":"普攻命中后，按实际伤害的 5/8/11/14% 回复生命。"},
	{"name":"碎阵锤","icon":preload("res://Sprites/Ui/Skill Icon/Spell/MagicWeapon.png"),
	"target":"enemy","windup":0.36,"reach":119.0,"radius":110.0,
	"cost":[115,165,215],"cd":[44.0,38.0,32.0],"power":[350,525,700],
	"desc":"重击指定敌人，周围敌人承受一半伤害。神杖使溅射提升至全额。"},
]

static func strike(b, target: Dictionary) -> void:
	var hp: float = target.hp
	b._hit(target,b.loadout.stats.dmg,false)
	b.cue.emit("swing",b.hero.pos,target.pos,0.0)
	if b.loadout.ranks[2] <= 0: return
	var gain := minf(b.hero.max_hp - b.hero.hp,(hp - target.hp) * b.power(2) / 100.0)
	if gain > 0:
		Core.restore(b.hero, gain)
		b.cue.emit("heal",b.hero.pos,b.hero.pos,gain)

static func release(b, slot: int) -> void:
	var h: Dictionary = b.hero
	var damage: float = b.power(slot)
	match slot:
		0:
			b.cue.emit("arc",h.pos,h.pos + h.dir,b.reach(0))
			for u in b.enemies:
				if u.hp <= 0 or h.pos.distance_to(u.pos) > b.reach(0): continue
				if absf(h.dir.angle_to(u.pos - h.pos)) <= HALF_ARC:
					b._hit(u,damage,false)
		1:
			h.pos = h.aim
			b.cue.emit("land",h.pos,h.pos,BOOK[1].radius)
			for u in b.enemies:
				if u.hp <= 0 or h.pos.distance_to(u.pos) > BOOK[1].radius: continue
				b.stun_enemy(u,1.4)
				b._hit(u,damage,false)
		3:
			b.cue.emit("crush",h.pos,h.aim,BOOK[3].radius)
			for u in b.enemies:
				if u.hp <= 0 or h.aim.distance_to(u.pos) > BOOK[3].radius: continue
				var full: bool = u.id == h.cast_id or b.loadout.stats.scepter
				b._hit(u,damage if full else damage * 0.5,false)
