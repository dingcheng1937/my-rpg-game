extends RefCounted
## Adapter for the training field's supplied hero/ability records. Keep 0..35
## reserved for Hunt, including Shadowraze's two extra equipable actions.
const Roster = preload("res://scenes/hero_lab/roster_data.gd")
const Costumes = preload("res://scenes/hero_lab/costumes.gd")
const Symbols = preload("res://scenes/hero_lab/symbols.gd")
const Arsenal = preload("res://scenes/hunt/classic/arsenal.gd")
const SCALE := Arsenal.Skills.SCALE
# Party separation holds bodies 54 px apart (64 for a pursuit captain).
# Warcraft's melee ranges measure from the edge of the target hull.
const HULL := 28.0

enum {
	CALL = 36, HELIX, BLOOD, BLINK,
	SHRAPNEL, HEADSHOT, AIM, FERVOR,
	BONDS, ARC, STATIC_FIELD, SEAL,
	STORM, CASK, VACUUM, GUSH,
	WORD, WARD, BRILLIANCE, GRAVE,
	WOLVES, INNER_BEAST, BLOODLUST, SHELL,
	CULL, ASSASSINATE, POLARITY, OFFERING, ANGEL, TRANCE, END,
}
const ROLES := [5,6,7]
const CODES := ["Opgh","Usyl","E01C"]
const STARTERS := [CALL,SHRAPNEL,BONDS]
const SCHOOLS := ["先手承伤","远程输出","连锁法术","控场破甲","续航救援","召唤强化","收割","团控","团队增益"]
const ULT_LEVELS := [6,11,16]
const RESCUE := [WORD,WARD,BRILLIANCE,GRAVE,BLOOD]
# Raw ability, target type, radius, primary values, description.
const SPECS := [
	["A0I6","self",300,[2,2.4,2.8,3.2],"嘲讽身边敌人，强迫他们攻击自己，期间护甲提高 40。"],
	["A0C6","passive",275,[100,135,170,205],"受到普攻时有机会旋斩周围敌人，造成物理伤害。未触发会累积概率。"],
	["A0CL","passive",0,[3,6,9,12],"提高护甲，每秒额外回复 2/3/4/5 点生命。"],
	["AEbl","ground",0,[1000,1075,1150,1225],"瞬移至指定位置，可越过障碍。超出距离时沿目标方向闪到最远处。"],
	["A2ZO","ground",400,[12,24,36,48],"1.2 秒后落弹，持续 10 秒，每秒伤害并减速。重叠不叠伤。最多 3 发，每 40 秒补 1 发。"],
	["A03S","passive",0,[15,40,65,90],"普攻有 40% 概率追加物理伤害，短暂降低目标移速和攻速。"],
	["A03U","passive",0,[100,200,300,400],"提高持有者的普通攻击距离。"],
	["A0O0","passive",0,[16,22,28,34],"连续普攻同一目标叠加攻速，最多 4 层。换目标重新累积。"],
	["A0J5","enemy",700,[3,4,5,6],"连接目标和附近敌人 25 秒。任一目标受伤时，其余各承受 25% 传伤，传伤不会再次传递。"],
	["A020","enemy",500,[85,100,115,145],"电弧跳向附近未命中的敌人，最多命中 5/7/9/15 个目标。"],
	["A0N5","passive",1200,[5,7,9,11],"每次释放主动技能，对附近交战敌人造成当前生命值一定百分比的魔法伤害。"],
	["A2HN","enemy",0,[30,35,40,45],"沉默敌人 3/4/5/6 秒，期间提高其受到的魔法伤害。"],
	["A190","enemy",255,[100,175,250,325],"投出飞锤，对目标和周围敌人造成魔法伤害并眩晕 2 秒。"],
	["A0NM","enemy",600,[2,4,6,8],"药剂在敌人间弹跳，晕眩英雄 1 秒、普通敌人 5 秒，可重复命中。"],
	["A0QE","ground",250,[40,80,120,160],"用半秒把范围内敌人拉向中心并造成魔法伤害。范围随等级扩大。"],
	["A046","enemy",0,[110,160,210,260],"冲击目标使其减速 40%，降低 2/3/4/5 点护甲，持续 4 秒。"],
	["A0AS","unit",0,[15,25,35,45],"对友军每秒治疗，对敌人每秒造成魔法伤害，持续 11 秒。"],
	["A047","ground",500,[2,3,4,5],"放下可被击破的守卫，持续 25 秒。附近友军每秒按最大生命值百分比回复。"],
	["AHab","passive",0,[1,1.5,2,2.5],"全队每秒额外回复法力，持有者效果翻倍。同名光环取最强。"],
	["A10L","ally",0,[5,5,5,5],"使一名友军 5 秒内至少保留 1 点生命。升级降低冷却并增加施法距离。"],
	["A03D","self",0,[2,2,2,2],"召唤两只可以指挥的狼，持续 55 秒。再次施法替换自己的狼群。升级强化狼。"],
	["A0BD","passive",900,[15,25,35,45],"提高周围友军和召唤物的攻击速度。同名光环取最强。"],
	["A083","ally",0,[20,30,40,50],"提高友军攻击速度和 10/12/14/16% 移速，持续 30 秒。"],
	["A0QG","ally",250,[30,50,70,90],"给友军套上持续 20 秒的外壳，每 0.1 秒灼烧附近敌人。"],
	["A0E2","enemy",900,[250,325,400],"斩杀低生命敌人，成功时重置冷却并加速 900 范围内友军。否则造成魔法伤害。神杖提高阈值。"],
	["A04P","enemy",0,[355,505,655],"远距离瞄准后射击，造成高额魔法伤害和短暂眩晕。出手前丢失目标会取消。"],
	["A29L","self",410,[2.25,3,3.75],"将身边敌人拉到面前，造成伤害并眩晕。"],
	["S008","ground",600,[900,1200,1500],"0.5 秒后砸晕区域内敌人并召出地狱火，灼烧周围敌人 60 秒。神杖召出两只。"],
	["A0ER","self",600,[6,7,8],"周围友军获得 1000 护甲并持续回复生命，抵挡物理攻击。"],
	["A1EJ","self",0,[60,120,180],"全队与场上的召唤物提高攻击速度，持续 7 秒。"],
]
const COMBOS := [
	[CALL,HELIX,"怒吼吸引普攻，触发反击螺旋。"],
	[CALL,SHELL,"先套壳，再怒吼把敌人留在身边。"],
	[CALL,SHRAPNEL,"在落弹区怒吼，延长敌人停留时间。"],
	[CALL,BLOOD,"护甲与回血让前排能多扛一轮。"],
	[CALL,BLINK,"闪进人群立刻怒吼，保护后排。"],
	[CALL,POLARITY,"怒吼结束再接两极反转，延长控制。"],
	[HELIX,SHELL,"贴身挨打时，螺旋和外壳同时清群。"],
	[BONDS,ARC,"连锁闪电命中多个连接目标，分别传伤。"],
	[BONDS,SHRAPNEL,"先连接再落弹，让每次命中都能传伤。"],
	[BONDS,SEAL,"封印一个连接目标，再集火传伤。"],
	[BONDS,CASK,"药剂在连接目标间反复弹跳。"],
	[BONDS,CULL,"传伤压低血线，接淘汰之刃连斩。"],
	[STATIC_FIELD,ARC,"同一人装备两招，频繁施法触发静电场。"],
	[ARC,SEAL,"封印提高魔法伤害，再用电弧集火。"],
	[SHRAPNEL,VACUUM,"把分散的敌人拉进落弹区。"],
	[SHRAPNEL,STORM,"落弹前用飞锤把敌人留在圈内。"],
	[VACUUM,STORM,"先聚拢敌人，再用飞锤群晕。"],
	[GUSH,FERVOR,"先减甲，再持续攻击同一目标。"],
	[GUSH,HEADSHOT,"减甲后，爆头追加的物理伤害更高。"],
	[BLOODLUST,FERVOR,"嗜血术让热血战魂更快叠满。"],
	[HEADSHOT,AIM,"拉开距离，用爆头减缓追兵。"],
	[HEADSHOT,TRANCE,"团队攻速提高，爆头机会更多。"],
	[AIM,ASSASSINATE,"远距离普攻压血，暗杀追击残敌。"],
	[WORD,GRAVE,"薄葬保住前排，暗言术趁机回血。"],
	[WARD,GRAVE,"薄葬期间留在守卫范围内回血。"],
	[CALL,ANGEL,"怒吼结束再开守护天使，继续扛普攻。"],
	[BRILLIANCE,ARC,"光环回蓝，支持连续释放闪电。"],
	[WOLVES,INNER_BEAST,"附近的狼也能提高攻速。"],
	[WOLVES,OFFERING,"狼群侧击，地狱火砸晕后排。"],
	[WOLVES,TRANCE,"召狼后再开战斗专注，全队一起加速。"],
	[WOLVES,WARD,"狼群与队友可以一起在守卫旁回血。"],
	[OFFERING,INNER_BEAST,"靠近地狱火，让它也获得攻速加成。"],
]

static var _rows := []


static func rows() -> Array:
	if not _rows.is_empty(): return _rows
	var by_code := {}
	for source in Roster.HEROES.values():
		for skill in source.skills: by_code[skill.id] = skill
	_rows = Arsenal._rows()
	assert(_rows.size()==CALL)
	for spec in SPECS:
		var id := _rows.size()
		var origin: Dictionary = by_code[spec[0]]
		var reach: float = 0.0 if spec[1] in ["self","passive"] else origin.reach[0]
		if id==SHRAPNEL: reach = 1800.0
		if id==BLINK: reach = spec[3][0]
		_rows.append({"code":origin.id,"name":origin.name,"icon":Symbols.icon(origin.id),
			"target":spec[1],"reach":reach*SCALE+(HULL if id==CULL else 0.0),"radius":spec[2]*SCALE,"power":spec[3],
			"windup":0.0 if spec[1]=="passive" else (1.7 if id==ASSASSINATE else 0.3),
			"cost":[50,50,50,50] if id==SHRAPNEL else origin.mp,
			"cd":[0.0,0.0,0.0,0.0] if id==SHRAPNEL else origin.cd,
			"ultimate":id>=CULL,"desc":spec[4],"school":SCHOOLS[school(id)]})
	return _rows


static func school(id: int) -> int:
	return floori((id-CALL)/4.0) if id<CULL else 6+floori((id-CULL)/2.0)


static func combo(id: int, equipped: Dictionary) -> String:
	for pair in COMBOS:
		if (id==pair[0] and equipped.has(pair[1])) or (id==pair[1] and equipped.has(pair[0])):
			return pair[2]
	return ""


static func profile(role: int) -> Dictionary:
	var i := ROLES.find(role)
	var code: String = CODES[i]
	var source: Dictionary = Roster.HEROES[code]
	var s: Dictionary = source.stats
	var stats := {"primary":{"力量":"str","敏捷":"agi","智力":"intel"}[source.attribute],
		"str":s.ustr,"agi":s.uagi,"intel":s.uint,"str_gain":s.ustp,"agi_gain":s.uagp,"intel_gain":s.uinp,
		"hp":s.uhpm,"mp":s.umpm,"hp_regen":s.uhpr,"regen":s.umpr,"armor":s.udef-1.0,
		"ias":100,"magic_resist":0.25,"speed":s.umvs,"turn_rate":18.0,"attack_range":s.ua1r,
		"projectile_speed":[0.0,3000.0,1200.0][i],"attack_period":s.ua1c,"attack_point":s.udp1,
		"backswing":s.ucbs}
	return {"name":"DOTA 术士" if code=="E01C" else source.name,"style":"rogue","code":code,
		"stats":stats,"roll":{"base":s.ua1b,"dice":s.ua1d,"sides":s.ua1s},
		"portrait":Costumes.sprite(code,"portrait"),"opening":[STARTERS[i]],"groups":[STARTERS[i]],
		"clue":rows()[STARTERS[i]].name,"tip":rows()[STARTERS[i]].desc}
