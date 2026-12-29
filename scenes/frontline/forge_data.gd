extends RefCounted
## Generated from data/dota/game/items.json by python tools/dota/items.py --write.
## Keep icon preloads explicit for the standalone resource collector.
const MIN_PRICE := 50
const CATEGORIES := ["常用装备","属性装备","材料","防具","兵器","法器","支援","战靴","进阶","卷轴"]
const PRODUCTS := [
	6,7,8,9,10,11,24,25,26,30,35,72,73,74,75,77,
	78,79,80,81,83,85,86,88,89,91,93,95,96,98,99,101,
	102,104,106,107,109,110,112,113,115,117,118,119,120,121,122,124,
	125,126,128,130,131,133,134,136,138,140,141,142,144,146,147,148,
	150,152,154,156,158,160,161,163,165,167,169,171,173,174,176,178,
	179,181,183,184,185,186,189,191,
]
const ALIASES := {
	18:"圆环",
	19:"力量手套",
	20:"敏捷便鞋",
	21:"智力斗篷",
	22:"树枝",
	23:"加速手套",
	24:"力量护腕",
	25:"敏捷系带",
	26:"智力挂件",
	30:"a杖 神杖 阿哈利姆 蓝杖 aghanim",
	31:"精气之球",
	32:"食人魔之斧 力量斧",
	33:"欢欣之刃",
	34:"魔力法杖",
	35:"bkb 黑皇杖 魔免",
	36:"速度之靴",
	37:"精灵皮靴",
	38:"巨人力量腰带",
	39:"法师长袍",
	40:"攻击之爪",
	41:"秘银锤",
	42:"锁甲",
	43:"短棍",
	44:"艺人面罩",
	45:"治疗指环",
	46:"虚无宝石",
	47:"回复戒指",
	48:"守护指环",
	49:"阔剑",
	50:"大剑",
	51:"恶魔刀锋",
	52:"鹰角弓",
	53:"铁意头盔",
	54:"振奋宝石",
	55:"死亡面具",
	56:"掠夺者之斧",
	57:"神秘法杖",
	58:"抗魔斗篷",
	59:"板甲",
	60:"圣者遗物",
	61:"极限法球",
	62:"活力之球",
	63:"能量之球",
	64:"标枪",
	65:"圆盾",
	66:"暗影护符",
	67:"淬毒之珠",
	68:"闪避护符",
	69:"幽魂权杖",
	70:"魔棒",
	72:"假腿 动力鞋 敏捷",
	73:"假腿 动力鞋 力量",
	74:"假腿 动力鞋 智力",
	75:"飞鞋 远行鞋",
	77:"相位鞋",
	78:"秘法鞋",
	79:"绿鞋 静谧之鞋",
	80:"坚韧球",
	81:"回复头巾",
	83:"玄冥盾牌",
	85:"圣殿指环",
	86:"点金手",
	88:"空明杖",
	89:"夜叉",
	91:"散华",
	93:"碎颅锤",
	95:"刃甲",
	96:"电锤",
	98:"散失之刃",
	99:"散失之刃",
	101:"支配头盔",
	102:"疯狂面具",
	104:"风杖",
	106:"振魂石",
	107:"梅肯",
	109:"双刀 散夜对剑",
	110:"黯灭",
	112:"狂战斧",
	113:"水晶剑",
	115:"分身斧",
	117:"隐刀",
	118:"红杖 dagon",
	119:"红杖 dagon",
	120:"红杖 dagon",
	121:"红杖 dagon",
	122:"红杖 dagon",
	124:"死灵书",
	125:"死灵书",
	126:"死灵书",
	128:"林肯法球",
	130:"圣剑",
	131:"大炮",
	133:"金箍棒 mkb",
	134:"辉耀",
	136:"龙心",
	138:"撒旦",
	140:"冰眼",
	141:"蝴蝶",
	142:"勇气勋章",
	144:"刷新球",
	146:"羊刀",
	147:"先锋盾",
	148:"秘法指环",
	150:"大电锤",
	152:"祭品",
	154:"强袭装甲",
	156:"血精石",
	158:"赤红甲",
	160:"挑战头巾",
	161:"臂章",
	163:"冰甲",
	165:"紫苑",
	167:"大魔棒",
	169:"推推棒",
	171:"笛子",
	173:"穷鬼盾",
	174:"骨灰盒",
	176:"魂戒",
	178:"虚灵刀",
	179:"战鼓",
	181:"纷争面纱",
	183:"阿托斯",
	184:"天堂之戟",
	185:"深渊之刃",
	186:"天鹰之戒",
	187:"动物信使 小鸡",
	188:"飞行信使卷轴",
	189:"飞行信使 飞鸡",
	190:"桃子",
	191:"六桃子",
}
const ITEMS := [
	{"id":"flint", "name":"燧石短刃", "price":105, "parts":[], "category":0, # 0
		"mods":{"dmg":9.0}, "desc":"攻击 +9",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Kunai.png")},
	{"id":"boots", "name":"旅人短靴", "price":110, "parts":[], "category":0, # 1
		"mods":{"speed":45.0}, "desc":"移速 +45",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Boot.png")},
	{"id":"mail", "name":"织铁护甲", "price":140, "parts":[], "category":0, # 2
		"mods":{"hp":55.0,"armor":2.0}, "desc":"生命 +55 · 护甲 +2",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Armor.png")},
	{"id":"ring", "name":"星沙指环", "price":95, "parts":[], "category":0, # 3
		"mods":{"mp":80.0,"regen":1.2}, "desc":"法力 +80 · 回蓝 +1.2/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"pendant", "name":"绯晶吊坠", "price":135, "parts":[], "category":0, # 4
		"mods":{"leech":0.08}, "desc":"普攻吸血 +8%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Amulet.png")},
	{"id":"tome", "name":"余烬之书", "price":125, "parts":[], "category":0, # 5
		"mods":{"spell":0.08}, "desc":"法术伤害 +8%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookFire.png")},
	{"id":"gale", "name":"羽风战靴", "price":370, "parts":[1,0,12], "category":0, # 6
		"mods":{"speed":82.0,"dmg":13.0,"ias":25.0}, "desc":"移速 +82 · 攻击 +13 · 攻速 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Upgrade.png")},
	{"id":"scales", "name":"护心鳞甲", "price":480, "parts":[2,2,13], "category":0, # 7
		"mods":{"hp":245.0,"armor":6.0}, "desc":"生命 +245 · 护甲 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Helmet.png")},
	{"id":"codex", "name":"星火法典", "price":430, "parts":[3,5,14], "category":0, # 8
		"mods":{"mp":150.0,"regen":2.5,"spell":0.18}, "desc":"法力 +150 · 回蓝 +2.5/秒 · 法伤 +18%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookLight.png")},
	{"id":"dusk", "name":"暮色长刃", "price":450, "parts":[0,4,15], "category":0, # 9
		"mods":{"dmg":24.0,"ias":10.0,"leech":0.15}, "desc":"攻击 +24 · 攻速 +10 · 普攻吸血 +15%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/MagicWeapon.png")},
	{"id":"tide", "name":"潮汐灵珠", "price":890, "parts":[8,4,16], "category":0, # 10
		"mods":{"mp":220.0,"regen":3.5,"spell":0.24,"spell_leech":0.1,"leech":0.08}, "desc":"法力 +220 · 回蓝 +3.5/秒 · 法伤 +24% · 法吸 +10% · 普攻吸血 +8%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png")},
	{"id":"star", "name":"烁星轮", "price":880, "parts":[9,0,17], "category":0, # 11
		"mods":{"dmg":43.0,"ias":35.0,"leech":0.19}, "desc":"攻击 +43 · 攻速 +35 · 普攻吸血 +19%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Shuriken.png")},
	{"id":"gale_scroll", "name":"羽风卷轴", "price":155, "parts":[], "category":9, # 12
		"mods":{}, "desc":"用于合成羽风战靴",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"scales_scroll", "name":"护心卷轴", "price":200, "parts":[], "category":9, # 13
		"mods":{}, "desc":"用于合成护心鳞甲",
		"icon":preload("res://Sprites/Items/Scroll/ScrollRock.png")},
	{"id":"codex_scroll", "name":"星火卷轴", "price":210, "parts":[], "category":9, # 14
		"mods":{}, "desc":"用于合成星火法典",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"dusk_scroll", "name":"暮色卷轴", "price":210, "parts":[], "category":9, # 15
		"mods":{}, "desc":"用于合成暮色长刃",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Scroll.png")},
	{"id":"tide_scroll", "name":"潮汐卷轴", "price":325, "parts":[], "category":9, # 16
		"mods":{}, "desc":"用于合成潮汐灵珠",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"star_scroll", "name":"烁星卷轴", "price":325, "parts":[], "category":9, # 17
		"mods":{}, "desc":"用于合成烁星轮",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"morning", "name":"晨星环", "price":165, "parts":[], "category":1, # 18
		"mods":{"str":2,"agi":2,"intel":2}, "desc":"全属性 +2",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")},
	{"id":"ironfist", "name":"赤铁拳套", "price":150, "parts":[], "category":1, # 19
		"mods":{"str":3}, "desc":"力量 +3",
		"icon":preload("res://Sprites/Items/Resource/GemRed.png")},
	{"id":"leaf", "name":"翠叶轻履", "price":150, "parts":[], "category":1, # 20
		"mods":{"agi":3}, "desc":"敏捷 +3",
		"icon":preload("res://Sprites/Items/Resource/GemGreen.png")},
	{"id":"frost", "name":"霜纹披肩", "price":150, "parts":[], "category":1, # 21
		"mods":{"intel":3}, "desc":"智力 +3",
		"icon":preload("res://Sprites/Items/Resource/GemPurple.png")},
	{"id":"twig", "name":"幼木枝", "price":50, "parts":[], "category":1, # 22
		"mods":{"str":1,"agi":1,"intel":1}, "desc":"全属性 +1",
		"icon":preload("res://Sprites/Items/Resource/Branch.png")},
	{"id":"swiftness", "name":"逐风手套", "price":500, "parts":[], "category":1, # 23
		"mods":{"ias":15}, "desc":"攻速 +15",
		"icon":preload("res://Sprites/Items/Resource/feather.png")},
	{"id":"crag", "name":"赤岩护腕", "price":525, "parts":[18,19,27], "category":1, # 24
		"mods":{"str":6,"agi":3,"intel":3,"dmg":3}, "desc":"力量 +6 · 敏捷 +3 · 智力 +3 · 攻击 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png")},
	{"id":"shade", "name":"逐影束带", "price":485, "parts":[18,20,28], "category":1, # 25
		"mods":{"str":3,"agi":6,"intel":3,"dmg":3}, "desc":"力量 +3 · 敏捷 +6 · 智力 +3 · 攻击 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbPlant.png")},
	{"id":"spring", "name":"静泉挂坠", "price":470, "parts":[18,21,29], "category":1, # 26
		"mods":{"str":3,"agi":3,"intel":6,"dmg":3}, "desc":"力量 +3 · 敏捷 +3 · 智力 +6 · 攻击 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png")},
	{"id":"crag_scroll", "name":"赤岩卷轴", "price":210, "parts":[], "category":1, # 27
		"mods":{}, "desc":"用于合成赤岩护腕",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"shade_scroll", "name":"逐影卷轴", "price":170, "parts":[], "category":1, # 28
		"mods":{}, "desc":"用于合成逐影束带",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"spring_scroll", "name":"静泉卷轴", "price":155, "parts":[], "category":1, # 29
		"mods":{}, "desc":"用于合成静泉挂坠",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"scepter", "name":"星辉神杖", "price":4200, "parts":[31,32,33,34], "category":5, # 30
		"mods":{"str":10,"agi":10,"intel":10,"hp":200,"mp":150}, "desc":"全属性 +10 · 生命 +200 · 法力 +150 · 强化术士大招",
		"icon":preload("res://Sprites/Ui/Skill Icon/Meteo/Sun.png")},
	{"id":"point", "name":"碧空晶核", "price":1200, "parts":[], "category":2, # 31
		"mods":{"hp":200,"mp":150}, "desc":"生命 +200 · 法力 +150",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png")},
	{"id":"force", "name":"岩脊战斧", "price":1000, "parts":[], "category":2, # 32
		"mods":{"str":10}, "desc":"力量 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png")},
	{"id":"lunar", "name":"追月刃", "price":1000, "parts":[], "category":2, # 33
		"mods":{"agi":10}, "desc":"敏捷 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Kunai.png")},
	{"id":"wisdom", "name":"群星短杖", "price":1000, "parts":[], "category":2, # 34
		"mods":{"intel":10}, "desc":"智力 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/MagicWeapon.png")},
	{"id":"ward_sigil", "name":"玄金护符", "price":3975, "parts":[41,32,71], "category":3, # 35
		"mods":{"str":10,"dmg":24}, "desc":"力量 +10 · 攻击 +24 · 主动法术免疫",
		"icon":preload("res://Sprites/Ui/Skill Icon/Meteo/Moon.png")},
	{"id":"hiker", "name":"旅行布鞋", "price":450, "parts":[], "category":2, # 36
		"mods":{"speed":50}, "desc":"移速 +50",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Boot.png")},
	{"id":"ribbon", "name":"轻羽缎带", "price":450, "parts":[], "category":2, # 37
		"mods":{"agi":6}, "desc":"敏捷 +6",
		"icon":preload("res://Sprites/Items/Resource/feather.png")},
	{"id":"girdle", "name":"巨岩腰带", "price":450, "parts":[], "category":2, # 38
		"mods":{"str":6}, "desc":"力量 +6",
		"icon":preload("res://Sprites/Items/Resource/GemRed.png")},
	{"id":"robe", "name":"星纹法袍", "price":450, "parts":[], "category":2, # 39
		"mods":{"intel":6}, "desc":"智力 +6",
		"icon":preload("res://Sprites/Items/Resource/GemPurple.png")},
	{"id":"steel", "name":"雪钢刃", "price":450, "parts":[], "category":2, # 40
		"mods":{"dmg":9}, "desc":"攻击 +9",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"hammer", "name":"月银锤", "price":1600, "parts":[], "category":2, # 41
		"mods":{"dmg":24}, "desc":"攻击 +24",
		"icon":preload("res://Sprites/Items/Resource/BarMithril.png")},
	{"id":"chain", "name":"锁子甲", "price":550, "parts":[], "category":2, # 42
		"mods":{"armor":5}, "desc":"护甲 +5",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Armor.png")},
	{"id":"twigstaff", "name":"铁木棍", "price":900, "parts":[], "category":2, # 43
		"mods":{"dmg":10,"ias":10}, "desc":"攻击 +10 · 攻速 +10",
		"icon":preload("res://Sprites/Items/Resource/Branch.png")},
	{"id":"mask", "name":"月影面具", "price":325, "parts":[], "category":2, # 44
		"mods":{"mana_pct":0.5}, "desc":"回蓝 +50%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")},
	{"id":"ringlife", "name":"生息戒", "price":875, "parts":[], "category":2, # 45
		"mods":{"hp_regen":5}, "desc":"回血 +5/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"void", "name":"幽谷石", "price":875, "parts":[], "category":2, # 46
		"mods":{"mana_pct":1}, "desc":"回蓝 +100%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png")},
	{"id":"regen", "name":"晨露戒", "price":350, "parts":[], "category":2, # 47
		"mods":{"hp_regen":2}, "desc":"回血 +2/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png")},
	{"id":"protect", "name":"铁纹环", "price":200, "parts":[], "category":2, # 48
		"mods":{"armor":3}, "desc":"护甲 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Counter.png")},
	{"id":"sword", "name":"长锋剑", "price":1200, "parts":[], "category":2, # 49
		"mods":{"dmg":18}, "desc":"攻击 +18",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")},
	{"id":"claymore", "name":"斩岩剑", "price":1400, "parts":[], "category":2, # 50
		"mods":{"dmg":21}, "desc":"攻击 +21",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png")},
	{"id":"demon", "name":"残阳巨剑", "price":2400, "parts":[], "category":2, # 51
		"mods":{"dmg":46}, "desc":"攻击 +46",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"eagle", "name":"翎羽弓", "price":3300, "parts":[], "category":2, # 52
		"mods":{"agi":25}, "desc":"敏捷 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png")},
	{"id":"helm", "name":"玄钢盔", "price":950, "parts":[], "category":2, # 53
		"mods":{"armor":5,"hp_regen":3}, "desc":"护甲 +5 · 回血 +3/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Helmet.png")},
	{"id":"haste", "name":"迅捷晶石", "price":2000, "parts":[], "category":2, # 54
		"mods":{"ias":55}, "desc":"攻速 +55",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Shuriken.png")},
	{"id":"death", "name":"噬血面具", "price":900, "parts":[], "category":2, # 55
		"mods":{"leech":0.15}, "desc":"吸血 +15%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png")},
	{"id":"reaver", "name":"山岳巨斧", "price":3200, "parts":[], "category":2, # 56
		"mods":{"str":25}, "desc":"力量 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png")},
	{"id":"mystic", "name":"星轨法杖", "price":2700, "parts":[], "category":2, # 57
		"mods":{"intel":25}, "desc":"智力 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png")},
	{"id":"cloak", "name":"灰雾斗篷", "price":550, "parts":[], "category":2, # 58
		"mods":{"magic_resist":0.15}, "desc":"魔抗 +15%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Mist.png")},
	{"id":"plate", "name":"霜钢板甲", "price":1400, "parts":[], "category":2, # 59
		"mods":{"armor":10}, "desc":"护甲 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")},
	{"id":"relic", "name":"古王遗刃", "price":3800, "parts":[], "category":2, # 60
		"mods":{"dmg":60}, "desc":"攻击 +60",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")},
	{"id":"orb", "name":"万象宝珠", "price":2100, "parts":[], "category":2, # 61
		"mods":{"str":10,"agi":10,"intel":10}, "desc":"全属性 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")},
	{"id":"life", "name":"血焰晶核", "price":1100, "parts":[], "category":2, # 62
		"mods":{"hp":250}, "desc":"生命 +250",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png")},
	{"id":"energy", "name":"魔光晶核", "price":1000, "parts":[], "category":2, # 63
		"mods":{"mp":250}, "desc":"法力 +250",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png")},
	{"id":"javelin", "name":"穿云枪", "price":1500, "parts":[], "category":2, # 64
		"mods":{"dmg":21}, "desc":"攻击 +21",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/RockSpike.png")},
	{"id":"stout", "name":"白木盾", "price":250, "parts":[], "category":2, # 65
		"mods":{"block":6}, "desc":"格挡 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")},
	{"id":"amulet", "name":"迷踪坠饰", "price":1400, "parts":[], "category":2, # 66
		"mods":{"ias":30}, "desc":"攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Amulet.png")},
	{"id":"venom", "name":"棘刺珠", "price":275, "parts":[], "category":2, # 67
		"mods":{"dmg":3}, "desc":"攻击 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Camouflage.png")},
	{"id":"evade", "name":"幻影符", "price":1800, "parts":[], "category":2, # 68
		"mods":{"evasion":0.25}, "desc":"闪避 +25%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/LuckUpgrade.png")},
	{"id":"ghost", "name":"灵体符", "price":1600, "parts":[], "category":2, # 69
		"mods":{"str":7,"agi":7,"intel":7}, "desc":"全属性 +7",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")},
	{"id":"stick", "name":"晨木短杖", "price":200, "parts":[], "category":2, # 70
		"mods":{"regen":0.4}, "desc":"回蓝 +0.4/秒",
		"icon":preload("res://Sprites/Items/Resource/Branch.png")},
	{"id":"ward_plan", "name":"玄金卷轴", "price":1375, "parts":[], "category":9, # 71
		"mods":{}, "desc":"用于合成玄金护符",
		"icon":preload("res://Sprites/Items/Scroll/ScrollRock.png")},
	{"id":"tread_a", "name":"翠羽战靴", "price":1400, "parts":[36,37,23], "category":7, # 72
		"mods":{"speed":50,"agi":8,"ias":30}, "desc":"移速 +50 · 敏捷 +8 · 攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbPlant.png")},
	{"id":"tread_s", "name":"赤岩战靴", "price":1400, "parts":[36,38,23], "category":7, # 73
		"mods":{"speed":50,"str":8,"ias":30}, "desc":"移速 +50 · 力量 +8 · 攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png")},
	{"id":"tread_i", "name":"靛星战靴", "price":1400, "parts":[36,39,23], "category":7, # 74
		"mods":{"speed":50,"intel":8,"ias":30}, "desc":"移速 +50 · 智力 +8 · 攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png")},
	{"id":"stride", "name":"逐光行靴", "price":2450, "parts":[36,76], "category":7, # 75
		"mods":{"speed":100}, "desc":"移速 +100",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Upgrade.png")},
	{"id":"stride_plan", "name":"逐光卷轴", "price":2000, "parts":[], "category":9, # 76
		"mods":{}, "desc":"用于合成逐光行靴",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"phase", "name":"疾风刃靴", "price":1350, "parts":[36,40,40], "category":7, # 77
		"mods":{"speed":50,"dmg":24}, "desc":"移速 +50 · 攻击 +24",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"arcane", "name":"星泉法靴", "price":1450, "parts":[36,63], "category":7, # 78
		"mods":{"speed":55,"mp":250}, "desc":"移速 +55 · 法力 +250",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png")},
	{"id":"quiet", "name":"青苔软靴", "price":1000, "parts":[36,48,47], "category":7, # 79
		"mods":{"speed":90,"armor":4,"hp_regen":12}, "desc":"移速 +90 · 护甲 +4 · 回血 +12/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookPlant.png")},
	{"id":"spirit", "name":"澄心珠", "price":1750, "parts":[45,46], "category":6, # 80
		"mods":{"mana_pct":1.25,"hp_regen":5,"dmg":10}, "desc":"回蓝 +125% · 回血 +5/秒 · 攻击 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")},
	{"id":"hood", "name":"草木头环", "price":600, "parts":[47,22,82], "category":6, # 81
		"mods":{"str":2,"agi":2,"intel":2,"hp_regen":3}, "desc":"全属性 +2 · 回血 +3/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbPlant.png")},
	{"id":"hood_plan", "name":"草木卷轴", "price":200, "parts":[], "category":9, # 82
		"mods":{}, "desc":"用于合成草木头环",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"buckler", "name":"行军圆盾", "price":800, "parts":[42,22,84], "category":3, # 83
		"mods":{"armor":5,"str":2,"agi":2,"intel":2}, "desc":"护甲 +5 · 全属性 +2",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")},
	{"id":"buckler_plan", "name":"行军卷轴", "price":200, "parts":[], "category":9, # 84
		"mods":{}, "desc":"用于合成行军圆盾",
		"icon":preload("res://Sprites/Items/Scroll/ScrollRock.png")},
	{"id":"keeper", "name":"守夜指环", "price":525, "parts":[48,44], "category":6, # 85
		"mods":{"regen":0.65,"armor":3,"dmg":6}, "desc":"回蓝 +0.65/秒 · 护甲 +3 · 攻击 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"forgehand", "name":"铸金手甲", "price":2050, "parts":[23,87], "category":6, # 86
		"mods":{"ias":30}, "desc":"攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Job & Action/Punch.png")},
	{"id":"golden_plan", "name":"铸金卷轴", "price":1550, "parts":[], "category":9, # 87
		"mods":{}, "desc":"用于合成铸金手甲",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"oblivion", "name":"苍穹杖", "price":1675, "parts":[43,39,44], "category":5, # 88
		"mods":{"ias":10,"mana_pct":0.75,"intel":6,"dmg":15}, "desc":"攻速 +10 · 回蓝 +75% · 智力 +6 · 攻击 +15",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/MagicWeapon.png")},
	{"id":"swift", "name":"飞燕刃", "price":2050, "parts":[33,37,90], "category":4, # 89
		"mods":{"agi":16,"ias":15,"speed_pct":0.1}, "desc":"敏捷 +16 · 攻速 +15 · 移速 +10%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png")},
	{"id":"swift_plan", "name":"飞燕卷轴", "price":600, "parts":[], "category":9, # 90
		"mods":{}, "desc":"用于合成飞燕刃",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"heavy", "name":"断岳刀", "price":2050, "parts":[32,38,92], "category":4, # 91
		"mods":{"str":16,"dmg":10}, "desc":"力量 +16 · 攻击 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png")},
	{"id":"heavy_plan", "name":"断岳卷轴", "price":600, "parts":[], "category":9, # 92
		"mods":{}, "desc":"用于合成断岳刀",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"maul", "name":"震地锤", "price":2950, "parts":[64,38,94], "category":4, # 93
		"mods":{"dmg":40,"str":6}, "desc":"攻击 +40 · 力量 +6",
		"icon":preload("res://Sprites/Items/Tool/Hammer.png")},
	{"id":"maul_plan", "name":"震地卷轴", "price":1000, "parts":[], "category":9, # 94
		"mods":{}, "desc":"用于合成震地锤",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"thorns", "name":"镜刃战甲", "price":2200, "parts":[49,42,39], "category":3, # 95
		"mods":{"dmg":22,"armor":6,"intel":10}, "desc":"攻击 +22 · 护甲 +6 · 智力 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Armor.png")},
	{"id":"storm", "name":"雷鸣锤", "price":2800, "parts":[41,23,97], "category":4, # 96
		"mods":{"dmg":24,"ias":25}, "desc":"攻击 +24 · 攻速 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png")},
	{"id":"storm_plan", "name":"雷鸣卷轴", "price":700, "parts":[], "category":9, # 97
		"mods":{}, "desc":"用于合成雷鸣锤",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"purge", "name":"沉默刃Ⅰ", "price":3150, "parts":[33,33,39,100], "category":4, # 98
		"mods":{"agi":20,"intel":6}, "desc":"敏捷 +20 · 智力 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Kunai.png")},
	{"id":"purge2", "name":"沉默刃Ⅱ", "price":3850, "parts":[98,100], "category":4, # 99
		"mods":{"agi":35,"intel":10}, "desc":"敏捷 +35 · 智力 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Shuriken.png")},
	{"id":"purge_plan", "name":"沉默卷轴", "price":700, "parts":[], "category":9, # 100
		"mods":{}, "desc":"用于合成沉默刃Ⅰ",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"dominion", "name":"征服者盔", "price":1850, "parts":[53,55], "category":3, # 101
		"mods":{"armor":5,"hp_regen":3,"dmg":20,"leech":0.15}, "desc":"护甲 +5 · 回血 +3/秒 · 攻击 +20 · 吸血 +15%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Helmet.png")},
	{"id":"blood", "name":"血怒面具", "price":1800, "parts":[55,103], "category":4, # 102
		"mods":{"leech":0.2}, "desc":"吸血 +20%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png")},
	{"id":"blood_plan", "name":"血怒卷轴", "price":900, "parts":[], "category":9, # 103
		"mods":{}, "desc":"用于合成血怒面具",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"cyclone", "name":"回风权杖", "price":2850, "parts":[44,34,46,105], "category":5, # 104
		"mods":{"intel":10,"mana_pct":1.5,"speed":40}, "desc":"智力 +10 · 回蓝 +150% · 移速 +40",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png")},
	{"id":"cyclone_plan", "name":"回风卷轴", "price":650, "parts":[], "category":9, # 105
		"mods":{}, "desc":"用于合成回风权杖",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"well", "name":"魂泉晶核", "price":3300, "parts":[31,63,62], "category":5, # 106
		"mods":{"hp":450,"mp":400,"mana_pct":1,"hp_regen":4}, "desc":"生命 +450 · 法力 +400 · 回蓝 +100% · 回血 +4/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png")},
	{"id":"springveil", "name":"长青披风", "price":2300, "parts":[81,83,108], "category":6, # 107
		"mods":{"str":5,"agi":5,"intel":5,"armor":5,"hp_regen":4}, "desc":"全属性 +5 · 护甲 +5 · 回血 +4/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png")},
	{"id":"heal_plan", "name":"长青卷轴", "price":900, "parts":[], "category":9, # 108
		"mods":{}, "desc":"用于合成长青披风",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"twins", "name":"双月刃", "price":4100, "parts":[91,89], "category":8, # 109
		"mods":{"agi":16,"str":16,"ias":16,"dmg":16,"speed_pct":0.16}, "desc":"敏捷 +16 · 力量 +16 · 攻速 +16 · 攻击 +16 · 移速 +16%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")},
	{"id":"rend", "name":"烈阳双锤", "price":4100, "parts":[41,41,111], "category":4, # 110
		"mods":{"dmg":60}, "desc":"攻击 +60",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"rend_plan", "name":"烈阳卷轴", "price":900, "parts":[], "category":9, # 111
		"mods":{}, "desc":"用于合成烈阳双锤",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"cleaver", "name":"破阵巨刃", "price":4350, "parts":[80,49,50], "category":4, # 112
		"mods":{"mana_pct":1.5,"hp_regen":6,"dmg":65}, "desc":"回蓝 +150% · 回血 +6/秒 · 攻击 +65",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Cut.png")},
	{"id":"critical", "name":"裂锋剑", "price":2150, "parts":[40,49,114], "category":4, # 113
		"mods":{"dmg":30,"crit_chance":0.2,"crit":1.75}, "desc":"攻击 +30 · 暴击 +20% · 暴伤 ×1.75",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")},
	{"id":"critical_plan", "name":"裂锋卷轴", "price":500, "parts":[], "category":9, # 114
		"mods":{}, "desc":"用于合成裂锋剑",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"mirror", "name":"幻羽刃", "price":4950, "parts":[89,61,116], "category":8, # 115
		"mods":{"agi":26,"str":10,"intel":10,"ias":15,"speed_pct":0.1}, "desc":"敏捷 +26 · 力量 +10 · 智力 +10 · 攻速 +15 · 移速 +10%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")},
	{"id":"mirror_plan", "name":"幻羽卷轴", "price":800, "parts":[], "category":9, # 116
		"mods":{}, "desc":"用于合成幻羽刃",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"veil", "name":"夜幕轻刃", "price":2800, "parts":[50,66], "category":4, # 117
		"mods":{"dmg":22,"ias":30}, "desc":"攻击 +22 · 攻速 +30",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Mist.png")},
	{"id":"spark1", "name":"星芒杖Ⅰ", "price":2720, "parts":[34,26,123], "category":5, # 118
		"mods":{"intel":13,"dmg":9,"str":3,"agi":3}, "desc":"智力 +13 · 攻击 +9 · 力量 +3 · 敏捷 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookRock.png")},
	{"id":"spark2", "name":"星芒杖Ⅱ", "price":3970, "parts":[118,123], "category":5, # 119
		"mods":{"intel":16,"dmg":9,"str":3,"agi":3}, "desc":"智力 +16 · 攻击 +9 · 力量 +3 · 敏捷 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookPlant.png")},
	{"id":"spark3", "name":"星芒杖Ⅲ", "price":5220, "parts":[119,123], "category":5, # 120
		"mods":{"intel":19,"dmg":9,"str":3,"agi":3}, "desc":"智力 +19 · 攻击 +9 · 力量 +3 · 敏捷 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png")},
	{"id":"spark4", "name":"星芒杖Ⅳ", "price":6470, "parts":[120,123], "category":5, # 121
		"mods":{"intel":22,"dmg":9,"str":3,"agi":3}, "desc":"智力 +22 · 攻击 +9 · 力量 +3 · 敏捷 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png")},
	{"id":"spark5", "name":"星芒杖Ⅴ", "price":7720, "parts":[121,123], "category":5, # 122
		"mods":{"intel":25,"dmg":9,"str":3,"agi":3}, "desc":"智力 +25 · 攻击 +9 · 力量 +3 · 敏捷 +3",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookFire.png")},
	{"id":"spark_plan", "name":"星芒卷轴", "price":1250, "parts":[], "category":9, # 123
		"mods":{}, "desc":"用于合成星芒杖Ⅰ",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"codex1", "name":"幽契书Ⅰ", "price":2700, "parts":[34,38,127], "category":5, # 124
		"mods":{"intel":15,"str":8}, "desc":"智力 +15 · 力量 +8",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png")},
	{"id":"codex2", "name":"幽契书Ⅱ", "price":3950, "parts":[124,127], "category":5, # 125
		"mods":{"intel":21,"str":12}, "desc":"智力 +21 · 力量 +12",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDarkness.png")},
	{"id":"codex3", "name":"幽契书Ⅲ", "price":5200, "parts":[125,127], "category":5, # 126
		"mods":{"intel":24,"str":16}, "desc":"智力 +24 · 力量 +16",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Necromancy.png")},
	{"id":"codex_plan", "name":"幽契卷轴", "price":1250, "parts":[], "category":9, # 127
		"mods":{}, "desc":"用于合成幽契书Ⅰ",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"sphere", "name":"织梦宝珠", "price":5175, "parts":[61,80,129], "category":8, # 128
		"mods":{"str":15,"agi":15,"intel":15,"hp_regen":6,"mana_pct":1.5,"dmg":10}, "desc":"全属性 +15 · 回血 +6/秒 · 回蓝 +150% · 攻击 +10 · 抵挡单体指向技能",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Alchemy.png")},
	{"id":"sphere_plan", "name":"织梦卷轴", "price":1325, "parts":[], "category":9, # 129
		"mods":{}, "desc":"用于合成织梦宝珠",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"rapier", "name":"破晓圣刃", "price":6200, "parts":[51,60], "category":8, # 130
		"mods":{"dmg":300}, "desc":"攻击 +300",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"sunder", "name":"天崩大剑", "price":5750, "parts":[113,51,132], "category":8, # 131
		"mods":{"dmg":81,"crit_chance":0.25,"crit":2.4}, "desc":"攻击 +81 · 暴击 +25% · 暴伤 ×2.4",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")},
	{"id":"sunder_plan", "name":"天崩卷轴", "price":1200, "parts":[], "category":9, # 132
		"mods":{}, "desc":"用于合成天崩大剑",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"staff", "name":"贯日长棍", "price":5400, "parts":[51,64,64], "category":8, # 133
		"mods":{"dmg":88,"ias":15}, "desc":"攻击 +88 · 攻速 +15",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/RockSpike.png")},
	{"id":"burn", "name":"日灼光刃", "price":5150, "parts":[60,135], "category":8, # 134
		"mods":{"dmg":65}, "desc":"攻击 +65",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbLight.png")},
	{"id":"sun_plan", "name":"日灼卷轴", "price":1350, "parts":[], "category":9, # 135
		"mods":{}, "desc":"用于合成日灼光刃",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"heart", "name":"龙脉之心", "price":5500, "parts":[56,62,137], "category":8, # 136
		"mods":{"str":40,"hp":300}, "desc":"力量 +40 · 生命 +300",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png")},
	{"id":"heart_plan", "name":"龙脉卷轴", "price":1200, "parts":[], "category":9, # 137
		"mods":{}, "desc":"用于合成龙脉之心",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"thirst", "name":"嗜血王冠", "price":6150, "parts":[56,101,139], "category":8, # 138
		"mods":{"leech":0.25,"str":25,"dmg":20,"armor":5}, "desc":"吸血 +25% · 力量 +25 · 攻击 +20 · 护甲 +5",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png")},
	{"id":"thirst_plan", "name":"嗜血卷轴", "price":1100, "parts":[], "category":9, # 139
		"mods":{}, "desc":"用于合成嗜血王冠",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"winter", "name":"冬夜之瞳", "price":5675, "parts":[61,61,31,67], "category":8, # 140
		"mods":{"str":25,"agi":25,"intel":25,"hp":250,"mp":250}, "desc":"全属性 +25 · 生命 +250 · 法力 +250",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png")},
	{"id":"butterfly", "name":"碧风长弓", "price":6000, "parts":[52,43,68], "category":8, # 141
		"mods":{"agi":30,"dmg":30,"ias":30,"evasion":0.35}, "desc":"敏捷 +30 · 攻击 +30 · 攻速 +30 · 闪避 +35%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png")},
	{"id":"courage", "name":"勇武勋章", "price":1200, "parts":[44,42,143], "category":6, # 142
		"mods":{"armor":7,"mana_pct":0.5}, "desc":"护甲 +7 · 回蓝 +50%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Amulet.png")},
	{"id":"courage_plan", "name":"勇武卷轴", "price":325, "parts":[], "category":9, # 143
		"mods":{}, "desc":"用于合成勇武勋章",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"renew", "name":"岁月宝珠", "price":5225, "parts":[80,88,145], "category":8, # 144
		"mods":{"hp_regen":5,"mana_pct":2,"dmg":40,"intel":6,"ias":10}, "desc":"回血 +5/秒 · 回蓝 +200% · 攻击 +40 · 智力 +6 · 攻速 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")},
	{"id":"renew_plan", "name":"岁月卷轴", "price":1800, "parts":[], "category":9, # 145
		"mods":{}, "desc":"用于合成岁月宝珠",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"sheep", "name":"月蚀权杖", "price":5675, "parts":[61,57,46], "category":8, # 146
		"mods":{"intel":35,"agi":10,"str":10,"mana_pct":1.5}, "desc":"智力 +35 · 敏捷 +10 · 力量 +10 · 回蓝 +150%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDarkness.png")},
	{"id":"wall", "name":"磐石塔盾", "price":2225, "parts":[62,45,65], "category":3, # 147
		"mods":{"hp":250,"hp_regen":6,"block":16}, "desc":"生命 +250 · 回血 +6/秒 · 格挡 +16",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")},
	{"id":"fountain", "name":"魔泉指环", "price":2040, "parts":[63,48,149], "category":6, # 148
		"mods":{"armor":4,"mp":300}, "desc":"护甲 +4 · 法力 +300",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"fountain_plan", "name":"魔泉卷轴", "price":840, "parts":[], "category":9, # 149
		"mods":{}, "desc":"用于合成魔泉指环",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"lightning", "name":"霹雳巨锤", "price":5700, "parts":[54,96,151], "category":8, # 150
		"mods":{"ias":80,"dmg":24}, "desc":"攻速 +80 · 攻击 +24",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png")},
	{"id":"bolt_plan", "name":"霹雳卷轴", "price":900, "parts":[], "category":9, # 151
		"mods":{}, "desc":"用于合成霹雳巨锤",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"offering", "name":"夜祭面具", "price":2075, "parts":[47,85,55,153], "category":6, # 152
		"mods":{"leech":0.16,"regen":0.8,"armor":5,"hp_regen":2}, "desc":"吸血 +16% · 回蓝 +0.8/秒 · 护甲 +5 · 回血 +2/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Necromancy.png")},
	{"id":"offering_plan", "name":"夜祭卷轴", "price":300, "parts":[], "category":9, # 153
		"mods":{}, "desc":"用于合成夜祭面具",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"assault", "name":"雷铸战甲", "price":5250, "parts":[54,59,42,155], "category":8, # 154
		"mods":{"armor":15,"ias":55}, "desc":"护甲 +15 · 攻速 +55",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Armor.png")},
	{"id":"assault_plan", "name":"雷铸卷轴", "price":1300, "parts":[], "category":9, # 155
		"mods":{}, "desc":"用于合成雷铸战甲",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"bloodgem", "name":"绯色魂石", "price":4900, "parts":[106,176,157], "category":8, # 156
		"mods":{"hp":500,"mp":400,"mana_pct":2,"hp_regen":9}, "desc":"生命 +500 · 法力 +400 · 回蓝 +200% · 回血 +9/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png")},
	{"id":"bloodgem_plan", "name":"绯色卷轴", "price":800, "parts":[], "category":9, # 157
		"mods":{}, "desc":"用于合成绯色魂石",
		"icon":preload("res://Sprites/Items/Scroll/ScrollThunder.png")},
	{"id":"crimson", "name":"朱砂重盾", "price":3850, "parts":[147,83,159], "category":3, # 158
		"mods":{"hp":250,"hp_regen":6,"str":2,"agi":2,"intel":2,"armor":5,"block":16}, "desc":"生命 +250 · 回血 +6/秒 · 全属性 +2 · 护甲 +5 · 格挡 +16",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")},
	{"id":"crimson_plan", "name":"朱砂卷轴", "price":825, "parts":[], "category":9, # 159
		"mods":{}, "desc":"用于合成朱砂重盾",
		"icon":preload("res://Sprites/Items/Scroll/ScrollRock.png")},
	{"id":"barrier", "name":"雾隐披肩", "price":2125, "parts":[47,47,45,58], "category":3, # 160
		"mods":{"magic_resist":0.3,"hp_regen":9}, "desc":"魔抗 +30% · 回血 +9/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Mist.png")},
	{"id":"armlet", "name":"兽纹护手", "price":2400, "parts":[23,53,40,162], "category":4, # 161
		"mods":{"dmg":9,"ias":15,"armor":5,"hp_regen":7}, "desc":"攻击 +9 · 攻速 +15 · 护甲 +5 · 回血 +7/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Hook.png")},
	{"id":"armlet_plan", "name":"兽纹卷轴", "price":500, "parts":[], "category":9, # 162
		"mods":{}, "desc":"用于合成兽纹护手",
		"icon":preload("res://Sprites/Items/Scroll/ScrollFire.png")},
	{"id":"frostplate", "name":"霜寒胸甲", "price":5060, "parts":[57,59,164], "category":3, # 163
		"mods":{"intel":30,"armor":15}, "desc":"智力 +30 · 护甲 +15",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png")},
	{"id":"frost_plan", "name":"霜寒卷轴", "price":960, "parts":[], "category":9, # 164
		"mods":{}, "desc":"用于合成霜寒胸甲",
		"icon":preload("res://Sprites/Items/Scroll/ScrollRock.png")},
	{"id":"orchid", "name":"凋零法杖", "price":4125, "parts":[88,88,166], "category":5, # 165
		"mods":{"intel":25,"ias":30,"dmg":30,"mana_pct":1.5}, "desc":"智力 +25 · 攻速 +30 · 攻击 +30 · 回蓝 +150%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png")},
	{"id":"orchid_plan", "name":"凋零卷轴", "price":775, "parts":[], "category":9, # 166
		"mods":{}, "desc":"用于合成凋零法杖",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"wand", "name":"扶桑短杖", "price":500, "parts":[70,22,22,22,168], "category":6, # 167
		"mods":{"str":3,"agi":3,"intel":3,"regen":0.6}, "desc":"全属性 +3 · 回蓝 +0.6/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookPlant.png")},
	{"id":"wand_plan", "name":"扶桑卷轴", "price":150, "parts":[], "category":9, # 168
		"mods":{}, "desc":"用于合成扶桑短杖",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"push", "name":"翔风权杖", "price":2250, "parts":[34,47,170], "category":5, # 169
		"mods":{"hp_regen":3,"intel":10}, "desc":"回血 +3/秒 · 智力 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png")},
	{"id":"push_plan", "name":"翔风卷轴", "price":900, "parts":[], "category":9, # 170
		"mods":{}, "desc":"用于合成翔风权杖",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"pipe", "name":"晨曦号角", "price":3525, "parts":[160,81,172], "category":6, # 171
		"mods":{"magic_resist":0.3,"hp_regen":13}, "desc":"魔抗 +30% · 回血 +13/秒",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png")},
	{"id":"pipe_plan", "name":"晨曦卷轴", "price":800, "parts":[], "category":9, # 172
		"mods":{}, "desc":"用于合成晨曦号角",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"pocket", "name":"轻羽圆盾", "price":550, "parts":[65,20,20], "category":3, # 173
		"mods":{"block":10,"agi":6}, "desc":"格挡 +10 · 敏捷 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Counter.png")},
	{"id":"urn", "name":"余魂瓮", "price":875, "parts":[44,19,19,175], "category":6, # 174
		"mods":{"mana_pct":0.5,"str":6}, "desc":"回蓝 +50% · 力量 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Necromancy.png")},
	{"id":"urn_plan", "name":"余魂卷轴", "price":250, "parts":[], "category":9, # 175
		"mods":{}, "desc":"用于合成余魂瓮",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"soulring", "name":"献祭指环", "price":800, "parts":[44,47,177], "category":6, # 176
		"mods":{"hp_regen":3,"mana_pct":0.5}, "desc":"回血 +3/秒 · 回蓝 +50%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"soul_plan", "name":"献祭卷轴", "price":125, "parts":[], "category":9, # 177
		"mods":{}, "desc":"用于合成献祭指环",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"ethereal", "name":"蝉翼刃", "price":4900, "parts":[52,69], "category":8, # 178
		"mods":{"agi":40,"str":10,"intel":10}, "desc":"敏捷 +40 · 力量 +10 · 智力 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")},
	{"id":"drum", "name":"行军鼓", "price":1850, "parts":[39,24,180], "category":6, # 179
		"mods":{"str":9,"agi":9,"intel":9,"dmg":3,"speed_pct":0.05,"ias":5}, "desc":"全属性 +9 · 攻击 +3 · 移速 +5% · 攻速 +5",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/Upgrade.png")},
	{"id":"drum_plan", "name":"战鼓卷轴", "price":875, "parts":[], "category":9, # 180
		"mods":{}, "desc":"合成行军鼓，或为已持有的行军鼓补满 6 次",
		"icon":preload("res://Sprites/Items/Scroll/ScrollPlant.png")},
	{"id":"discord", "name":"蚀月面具", "price":2690, "parts":[53,26,182], "category":5, # 181
		"mods":{"armor":6,"hp_regen":6,"str":6,"agi":6,"intel":6,"dmg":6}, "desc":"护甲 +6 · 回血 +6/秒 · 全属性 +6 · 攻击 +6",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png")},
	{"id":"discord_plan", "name":"蚀月卷轴", "price":1270, "parts":[], "category":9, # 182
		"mods":{}, "desc":"用于合成蚀月面具",
		"icon":preload("res://Sprites/Items/Scroll/ScrollIce.png")},
	{"id":"root", "name":"冰牢法杖", "price":3100, "parts":[34,34,62], "category":5, # 183
		"mods":{"hp":350,"intel":25}, "desc":"生命 +350 · 智力 +25",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png")},
	{"id":"halberd", "name":"天空长戟", "price":3850, "parts":[91,68], "category":4, # 184
		"mods":{"str":20,"dmg":25,"evasion":0.25}, "desc":"力量 +20 · 攻击 +25 · 闪避 +25%",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/RockSpike.png")},
	{"id":"abyss", "name":"渊底重刃", "price":6750, "parts":[93,60], "category":8, # 185
		"mods":{"dmg":100,"str":10}, "desc":"攻击 +100 · 力量 +10",
		"icon":preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png")},
	{"id":"aura", "name":"风鹰指环", "price":1010, "parts":[25,85], "category":6, # 186
		"mods":{"regen":0.65,"armor":3,"str":3,"intel":3,"agi":9,"dmg":9}, "desc":"回蓝 +0.65/秒 · 护甲 +3 · 力量 +3 · 智力 +3 · 敏捷 +9 · 攻击 +9",
		"icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png")},
	{"id":"courier", "name":"信使徽章", "price":120, "parts":[], "category":6, # 187
		"mods":{}, "desc":"使用后消耗徽章，本局自动配送储物箱物品 · 地面配送 12 秒",
		"icon":preload("res://Sprites/Items/Other/Letter.png")},
	{"id":"flight", "name":"飞行卷轴", "price":220, "parts":[], "category":9, # 188
		"mods":{}, "desc":"与信使徽章合成 · 已启用地面信使时，直接使用可升级为飞行配送",
		"icon":preload("res://Sprites/Items/Scroll/Scroll.png")},
	{"id":"flying_courier", "name":"飞羽信使徽章", "price":340, "parts":[187,188], "category":6, # 189
		"mods":{}, "desc":"使用后消耗徽章，本局自动配送储物箱物品 · 飞行配送 6 秒",
		"icon":preload("res://Sprites/Items/Other/Letter3.png")},
	{"id":"peach", "name":"山桃", "price":0, "parts":[], "category":-1, # 190
		"mods":{}, "desc":"特殊模式材料 · 六颗合成一枚仙桃 · 单路对局不出售",
		"icon":preload("res://Sprites/Items/Food/Nut2.png")},
	{"id":"greater_peach", "name":"仙桃", "price":0, "parts":[190,190,190,190,190,190], "category":-1, # 191
		"mods":{}, "desc":"特殊模式配方 · 单路对局不出售",
		"icon":preload("res://Sprites/Items/Potion/Heart.png")},
]
