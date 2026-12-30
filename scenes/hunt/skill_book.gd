extends RefCounted
## Skill IDs belong to this run's library, never to an input key.
const Mage = preload("res://scenes/frontline/abilities.gd")
const Guard = preload("res://scenes/arena_trial/vanguard.gd")
const Ranger = preload("res://scenes/hunt/ranger.gd")
const EMPTY := {"name":"空槽","target":"empty","icon":null,"windup":0.0,"reach":0.0,
	"radius":0.0,"power":[0],"cd":[0.0],"cost":[0],"desc":"在技能库中装配技能。"}

enum {
	WAVE, SEAL, EMBERS, THUNDER,
	SLASH, LEAP, SIPHON, HAMMER,
	ARROW, VAULT, VOLLEY, STAR,
	BLOOM, FROST, CHAIN, BARRIER,
	DRAIN, HAIL, GALE, HUSH,
	BREACH, BLINK, VORTEX, METEOR,
	AMBUSH, SPLASH, FOCUS, GRIT, REAP, ECHO,
	RAZE, SOUL, AURA, NOVA, MIDDLE, FAR,
}

const RAZES := [RAZE,MIDDLE,FAR]
const MAGE_GROUPS := [WAVE,SEAL,EMBERS,THUNDER]
const SHADOW_GROUPS := [RAZE,SOUL,AURA,NOVA]
const ACTION_GROUPS := {RAZE:RAZES}

static var ALL: Array = _registry()


static func _registry() -> Array:
	# Copy the rows so the hunt's casts and tooltips cannot alter other modes.
	var result: Array = []
	for source in [Mage.MAGE, Guard.BOOK, Ranger.BOOK]:
		for entry: Dictionary in source:
			result.append(entry.duplicate())
	for i in [THUNDER, HAMMER, STAR]: result[i].ultimate = true
	result[SLASH].windup = 0.18
	result[HAMMER].windup = 0.25
	result[WAVE].desc = "沿指定方向释放收窄的火浪，沿途每个敌人只受一次魔法伤害。"
	result[SEAL].desc = "在目标地点布阵，0.5 秒后造成魔法伤害并眩晕 1.6 至 2.5 秒。"
	result[EMBERS].desc = "每次施法增加攻速及 5% 至 8% 移速，持续 10 秒，最多 3 层。"
	result[LEAP].desc = "跃过障碍，落地造成物理伤害并眩晕周围敌人 1.4 秒。"
	result[SIPHON].desc = "普攻命中时，按实际伤害的一定比例回复生命。"
	result[VOLLEY].desc = "每第三次普攻附加物理伤害，切换目标保留计数。"
	result[STAR].icon = preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")
	result.append_array([
		_active("春芽", preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png"),
			"self",0,0,0.15, [60,70,80,90], [15,14,13,12], [80,140,200,260],
			"立即治疗自己，额外回复已损失生命的 10%。"),
		_active("霜林", preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png"),
			"ground",250,94,0.22, [75,85,95,105], [10,9,8,7], [75,125,175,225],
			"造成范围魔法伤害，降低 35% 移速和 45% 攻速，持续 3 秒。"),
		_active("鸣电", preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png"),
			"enemy",255,0,0.2, [75,90,105,120], [9,8,7,6], [110,165,220,275],
			"电弧在附近敌人之间跳跃，最多命中 4 人。每次跳跃魔法伤害减少 20%。"),
		_active("岩甲", preload("res://Sprites/Ui/Skill Icon/Spell/BookRock.png"),
			"self",0,0,0.1, [60,70,80,90], [17,16,15,14], [125,200,275,350],
			"为自己覆上持续 5 秒的护盾，吸收减伤后的伤害。"),
		_active("汲魂", preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png"),
			"enemy",205,0,0.25, [80,90,100,110], [12,11,10,9], [110,170,230,290],
			"汲取一个敌人的生命，回复实际魔法伤害的 55%。"),
		_active("落石雨", preload("res://Sprites/Ui/Skill Icon/Spell/WaterCanon.png"),
			"ground",260,105,0.27, [90,105,120,135], [12,11,10,9], [60,95,130,165],
			"每隔 0.5 秒落下一波碎石，连续 3 次造成范围物理伤害。"),
		_active("震风", preload("res://Sprites/Ui/Skill Icon/Spell/Mist.png"),
			"self",0,137,0.12, [70,80,90,100], [13,12,11,10], [70,120,170,220],
			"击退身边的敌人，造成魔法伤害并打断施法。"),
		_active("缄言", preload("res://Sprites/Ui/Skill Icon/Spell/BookDarkness.png"),
			"enemy",285,0,0.13, [60,65,70,75], [12,11,10,9], [85,130,175,220],
			"打断目标并使其 4 秒内无法施法。成功打断时魔法伤害加倍。"),
		_active("破隙", preload("res://Sprites/Ui/Skill Icon/Spell/Downgrade.png"),
			"enemy",210,0,0.16, [45,55,65,75], [10,9,8,7], [85,130,175,220],
			"先削减目标 7 点护甲，再造成物理伤害。减甲持续 5 秒，与勇气勋章不叠加。"),
		_active("夜渡", preload("res://Sprites/Ui/Skill Icon/Spell/Camouflage.png"),
			"ground",226,79,0.12, [65,75,85,95], [14,13,12,11], [100,155,210,265],
			"闪烁到指定位置，对落点周围的敌人造成魔法伤害，击中时回复 30 法力。"),
		_active("星涡", preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png"),
			"ground",245,146,0.35, [135,180,225], [46,40,34], [225,345,465],
			"将区域内的敌人吸向中心，眩晕 1.5 秒并造成魔法伤害。神杖增加 40 范围。"),
		_active("烬陨", preload("res://Sprites/Ui/Skill Icon/Spell/BookFire.png"),
			"enemy",275,117,0.30, [150,200,250], [52,46,40], [115,175,235],
			"向目标所在位置降下 4 轮火雨，每隔 0.6 秒造成范围魔法伤害。神杖多降 1 轮。"),
		_passive("伏击", preload("res://Sprites/Ui/Skill Icon/Spell/Vision.png"),
			[24,36,48,60], "普攻命中生命值高于 75% 的敌人时，提高普攻基础伤害。"),
		_passive("飞溅", preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png"),
			[18,26,34,42], "目标周围 110 范围内的其他敌人受到物理溅射伤害，按普攻实际伤害计算。"),
		_passive("凝神", preload("res://Sprites/Ui/Skill Icon/Spell/BookLight.png"),
			[4,7,10,13], "每次普攻造成伤害时回复法力。"),
		_passive("坚守", preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png"),
			[12,18,24,30], "生命低于 40% 时，受到的伤害按百分比减少。"),
		_passive("收割", preload("res://Sprites/Ui/Skill Icon/Spell/Necromancy.png"),
			[12,20,28,36], "击杀敌人回复生命和一半数值的法力，击杀队长效果翻倍。"),
		_passive("回响", preload("res://Sprites/Ui/Skill Icon/Spell/Alchemy.png"),
			[30,50,70,90], "施法后 6 秒内的下一次普攻附加物理伤害。连续施法刷新，不叠加。"),
	])
	return result


static func _active(title: String, icon: Texture2D, target: String, reach: float, radius: float,
		windup: float, cost: Array, cd: Array, power: Array, desc: String) -> Dictionary:
	return {"name":title, "icon":icon, "target":target, "reach":reach, "radius":radius,
		"windup":windup, "cost":cost, "cd":cd, "power":power, "desc":desc, "ultimate":power.size()==3}


static func _passive(title: String, icon: Texture2D, power: Array, desc: String) -> Dictionary:
	return _active(title, icon, "passive", 0, 0, 0, [0,0,0,0], [0,0,0,0], power, desc)
