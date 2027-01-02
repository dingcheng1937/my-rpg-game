extends RefCounted
## Rows 18–191 keep the project's 6.83d source indices. 0–17 are custom
## items for other modes. Standalone utilities follow at 192–205.
const Data = preload("res://scenes/frontline/forge_data.gd")
const Effects = preload("res://scenes/hunt/item_effects.gd")
const Supplies = preload("res://scenes/hunt/supplies.gd")
const CATEGORIES := ["消耗与辅助","属性","材料","防具","兵器","法器","支援","战靴","进阶","卷轴"]
const IDS := [
	18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
	33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47,
	48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62,
	63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77,
	78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92,
	93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107,
	108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122,
	123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 135, 136, 137,
	138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152,
	153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167,
	168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182,
	183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197,
	198, 199, 200, 201, 202, 203, 204, 205,
]
const NAMES := {
	18:"贵族圆环", 19:"力量手套", 20:"敏捷便鞋", 21:"智力斗篷", 22:"铁树枝干",
	23:"加速手套", 24:"护腕", 25:"幽灵系带", 26:"空灵挂件", 27:"护腕卷轴",
	28:"幽灵系带卷轴", 29:"空灵挂件卷轴", 30:"阿哈利姆神杖", 31:"精气之球", 32:"食人魔之斧",
	33:"欢欣之刃", 34:"魔力法杖", 35:"黑皇杖", 36:"速度之靴", 37:"精灵皮靴",
	38:"巨人力量腰带", 39:"法师长袍", 40:"攻击之爪", 41:"秘银锤", 42:"锁子甲",
	43:"短棍", 44:"艺人面罩", 45:"治疗指环", 46:"虚无宝石", 47:"回复戒指",
	48:"守护指环", 49:"阔剑", 50:"大剑", 51:"恶魔刀锋", 52:"鹰角弓",
	53:"铁意头盔", 54:"振奋宝石", 55:"死亡面具", 56:"掠夺者之斧", 57:"神秘法杖",
	58:"抗魔斗篷", 59:"板甲", 60:"圣者遗物", 61:"极限法球", 62:"活力之球",
	63:"能量之球", 64:"标枪", 65:"圆盾", 66:"暗影护符", 67:"淬毒之珠",
	68:"闪避护符", 69:"幽魂权杖", 70:"魔棒", 71:"黑皇杖卷轴", 72:"动力鞋·敏捷",
	73:"动力鞋·力量", 74:"动力鞋·智力", 75:"远行鞋", 76:"远行鞋卷轴", 77:"相位鞋",
	78:"秘法鞋", 79:"静谧之鞋", 80:"坚韧球", 81:"回复头巾", 82:"回复头巾卷轴",
	83:"玄冥盾牌", 84:"玄冥盾牌卷轴", 85:"圣殿指环", 86:"迈达斯之手", 87:"迈达斯之手卷轴",
	88:"空明杖", 89:"夜叉", 90:"夜叉卷轴", 91:"散华", 92:"散华卷轴",
	93:"碎颅锤", 94:"碎颅锤卷轴", 95:"刃甲", 96:"漩涡", 97:"漩涡卷轴",
	98:"散失之刃Ⅰ", 99:"散失之刃Ⅱ", 100:"散失之刃卷轴", 101:"支配头盔", 102:"疯狂面具",
	103:"疯狂面具卷轴", 104:"Eul的神圣法杖", 105:"Eul的神圣法杖卷轴", 106:"振魂石", 107:"梅肯斯姆",
	108:"梅肯斯姆卷轴", 109:"散夜对剑", 110:"黯灭", 111:"黯灭卷轴", 112:"狂战斧",
	113:"水晶剑", 114:"水晶剑卷轴", 115:"幻影斧", 116:"幻影斧卷轴", 117:"洛萨之锋",
	118:"达贡之神力Ⅰ", 119:"达贡之神力Ⅱ", 120:"达贡之神力Ⅲ", 121:"达贡之神力Ⅳ", 122:"达贡之神力Ⅴ",
	123:"达贡之神力卷轴", 124:"死灵书Ⅰ", 125:"死灵书Ⅱ", 126:"死灵书Ⅲ", 127:"死灵书卷轴",
	128:"林肯法球", 129:"林肯法球卷轴", 130:"圣剑", 131:"大炮", 132:"大炮卷轴",
	133:"金箍棒", 134:"辉耀", 135:"辉耀卷轴", 136:"恐鳌之心", 137:"恐鳌之心卷轴",
	138:"撒旦之邪力", 139:"撒旦之邪力卷轴", 140:"斯嘉蒂之眼", 141:"蝴蝶", 142:"勇气勋章",
	143:"勇气勋章卷轴", 144:"刷新球", 145:"刷新球卷轴", 146:"Guinsoo的邪恶镰刀", 147:"先锋盾",
	148:"秘法指环", 149:"秘法指环卷轴", 150:"雷神之锤", 151:"雷神之锤卷轴", 152:"弗拉迪米尔的祭品",
	153:"弗拉迪米尔的祭品卷轴", 154:"强袭装甲", 155:"强袭装甲卷轴", 156:"血精石", 157:"血精石卷轴",
	158:"赤红甲", 159:"赤红甲卷轴", 160:"挑战头巾", 161:"莫尔迪基安的臂章", 162:"莫尔迪基安的臂章卷轴",
	163:"希瓦的守护", 164:"希瓦的守护卷轴", 165:"紫苑", 166:"紫苑卷轴", 167:"大魔棒",
	168:"大魔棒卷轴", 169:"原力法杖", 170:"原力法杖卷轴", 171:"卡嘉之洞察长笛", 172:"卡嘉之洞察长笛卷轴",
	173:"穷鬼盾", 174:"影之灵龛", 175:"影之灵龛卷轴", 176:"灵魂之戒", 177:"灵魂之戒卷轴",
	178:"虚灵刀", 179:"韧鼓", 180:"韧鼓卷轴", 181:"纷争面纱", 182:"纷争面纱卷轴",
	183:"阿托斯之棍", 184:"天堂之戟", 185:"深渊之刃", 186:"天鹰之戒", 187:"动物信使",
	188:"飞行信使卷轴", 189:"飞行信使", 190:"桃子", 191:"大桃子", 192:"科勒的匕首",
	193:"压制之刃", 194:"真视宝石", 195:"回城卷轴", 196:"树之祭祀", 197:"治疗药膏",
	198:"净化药水", 199:"魔瓶", 200:"侦查守卫", 201:"岗哨守卫", 202:"显影之尘",
	203:"诡计之雾", 204:"奶酪", 205:"不朽之守护",
}
# Defined in the map but absent from normal vendor inventories. Keep
# the original recipes browsable without introducing a new supply source.
const REFERENCE := [148,149,190,191]
# Vendor overrides belong to individual ingredients. A recipe whose rare
# components were obtained as loot can still be completed out in the field.
const SECRET_STOCK := [31, 51, 52, 54, 56, 57, 60, 61, 71, 76, 145, 192, 194]
const PRICES := {192:2250,193:225,194:900,195:100,196:125,197:110,198:50,
	199:700,200:150,201:200,202:180,203:100,204:0,205:0}
const EXTRA_TERMS := {30:"A杖 蓝杖",35:"黑皇棒 BKB",96:"小电锤",104:"吹风 风杖",115:"分身斧",117:"影刃 隐刀",131:"代达罗斯之殇",136:"龙心",140:"冰眼",146:"羊刀",150:"大电锤",169:"推推棒",179:"战鼓",192:"跳刀 闪烁匕首 blink",193:"补刀斧",194:"宝石 反隐",
	195:"tp 传送",196:"吃树",197:"大药",198:"小蓝",199:"瓶子",200:"假眼",201:"真眼",202:"粉",203:"雾",205:"盾 复活盾"}
const SCROLLS := [27,28,29,71,76,82,84,87,90,92,94,97,100,103,105,108,111,114,116,123,127,129,132,135,137,139,143,145,149,151,153,155,157,159,162,164,166,168,170,172,175,177,180,182,188]
const SHEETS := [preload("res://Sprites/Hunt/Equipment.png"),
	preload("res://Sprites/Hunt/Materials.png"),preload("res://Sprites/Hunt/Relics.png"),
	preload("res://Sprites/Hunt/Supplies.png"),preload("res://Sprites/Hunt/Recipes.png")]
const CELLS := [
	18, 19, 20, 21, 23, 36, 40, 48, 39, 42, 44, 45,
	24, 25, 26, 41, 43, 53, 31, 32, 33, 34, 54, 59,
	51, 52, 56, 57, 60, 61, 35, 30, 113, 131, 141, 179,
	22, 37, 38, 46, 47, 49, 50, 55, 58, 62, 63, 64,
	65, 66, 67, 68, 69, 70, 72, 73, 74, 75, 77, 78,
	79, 80, 81, 83, 85, 86, 88, 89, 91, 93, 95, 96,
	98, 99, 101, 102, 104, 106, 107, 109, 110, 112, 115, 117,
	118, 119, 120, 121, 122, 124, 125, 126, 128, 130, 133, 134,
	136, 138, 140, 142, 144, 146, 147, 148, 150, 152, 154, 156,
	158, 160, 161, 163, 165, 167, 169, 171, 173, 174, 176, 178,
	181, 183, 184, 185, 186, 187, 189, 190, 191, 192, 193, 194,
	195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205,
]
const KEYS := ["1","2","Z","X","V","N"]
# Chest quality sets a budget, independent of the border on a finished item.
const CHEST_PRICES := [0, 549, 1000, 1600, 2250]
# Demon Edge, Eaglesong, Reaver, Mystic Staff, Sacred Relic, Cheese, Aegis.
const BOSS_PRIZES := [51, 52, 56, 57, 60, 204, 205]
# Early hunts focus on primary attributes and survival.
const EARLY_PRIZES := [52, 56, 57, 204, 205]
# These sheets use uneven gutters. Keep each region inside its own artwork.
const SCROLL_X := [0,182,360,538,715,892,1071,1254]
const SCROLL_Y := [0,178,357,532,707,877,1045,1230]
const RELIC_Y := [0,208,417,626,835,1032,1254]
static var _icons := {}


static func title(id: int) -> String:
	return NAMES.get(id,"")


static func scroll(id: int) -> bool:
	return id in SCROLLS


static func category(id: int) -> int:
	if scroll(id): return 9
	if id >= 190: return 0
	return Data.ITEMS[id].category if id in NAMES else -1


static func parts(id: int) -> Array:
	return Data.ITEMS[id].parts if id >= 18 and id < 192 else []


static func secret(id: int) -> bool:
	if id in SECRET_STOCK: return true
	for part in parts(id):
		if secret(part): return true
	return false


static func price(id: int) -> int:
	if id in REFERENCE: return 0
	if PRICES.has(id): return PRICES[id]
	return Data.ITEMS[id].price if id in NAMES else 0


static func aliases(id: int) -> String:
	var extra: String = EXTRA_TERMS.get(id,"")
	if id>=118 and id<=122: extra += " 大根 红杖 dagon "+str(id-117)
	if id>=72 and id<=74: extra += " 假腿"
	return ("%s %s %s" % [title(id),Data.ALIASES.get(id,""),extra]).to_lower()


static func mods(id: int) -> Dictionary:
	# Only this mode replaces the lane's flat poison and mana regeneration
	# bonuses with on-hit poison and spell-charge mechanics.
	if id in [67,70]: return {}
	if id==167: return {"str":3,"agi":3,"intel":3}
	if id>=118 and id<=122:
		return {"str":3,"agi":3,"intel":16+(id-118)*3,"dmg":9}
	return Data.ITEMS[id].mods if id >= 18 and id < 192 else {}


static func target(id: int) -> String:
	return Supplies.USE[id][0] if id in Supplies.USE else Effects.target(id)


static func active(id: int) -> bool:
	return target(id) != "none"


static func cost(id: int) -> float:
	return Supplies.USE[id][1] if id in Supplies.USE else Effects.cost(id)


static func cooldown(id: int) -> float:
	return Supplies.USE[id][2] if id in Supplies.USE else Effects.cooldown(id)


static func reach(id: int) -> float:
	return Supplies.USE[id][3] if id in Supplies.USE else Effects.reach(id)


static func initial_charges(id: int) -> int:
	return {196:4,199:3,200:2,201:2,202:2}.get(id,Effects.initial_charges(id))


static func desc(id: int) -> String:
	if not NAMES.has(id): return ""
	if id in [148,149]: return "旧配方，仅供查阅。秘法指环提供 4 护甲、300 法力，主动恢复 135 法力。"
	if id in [190,191]: return "特殊模式配方，六个桃子合成一个大桃子。常规对局不产出。"
	if id in Supplies.USE: return Supplies.USE[id][4]
	if id == 194: return "识破附近敌人伪装，普攻无视其闪避"
	if id == 205: return "死亡时消耗，原地满生命、满法力复活"
	if scroll(id):
		var products := PackedStringArray()
		for product in IDS:
			if id in parts(product): products.append(title(product))
		return "用于合成" + "、".join(products) + ("，也可补满韧鼓" if id==180 else "")
	var detail: String = Data.ITEMS[id].desc
	if id in [67,70]: return Effects.desc(id)
	if id==167: detail = "全属性 +3"
	if id>=118 and id<=122: detail = "全属性 +3 · 智力 +%d · 攻击 +9" % (mods(id).intel-3)
	if id==152: detail = detail.replace("吸血","近战吸血")
	for suffix in [" · 强化术士大招"," · 主动法术免疫"," · 抵挡单体指向技能"]:
		detail = detail.trim_suffix(suffix)
	var effect := Effects.desc(id)
	# The lane data stores an averaged block value for ranged characters.
	# Hunt rolls the actual block before applying armor.
	if id in [65,147,158,173]:
		detail = detail.replace("格挡 +%d" % mods(id).block,"").trim_prefix(" · ").trim_suffix(" · ")
		var shield := "80% 格挡近战 40 / 远程 20" if id in [147,158] else "60% 格挡近战 20 / 远程 10"
		if id==173: shield += "，对队长必定触发"
		detail = (detail+" · " if detail else "")+shield
	if id==36: effect = "鞋类移速取最高值"
	if not effect.is_empty(): detail += " · " + effect
	return detail


static func icon(id: int) -> Texture2D:
	if not NAMES.has(id): return null
	if not _icons.has(id):
		var index := CELLS.find(id)
		var page := 4 if scroll(id) else floori(index / 36.0)
		var columns := 7 if page==4 else 6
		var cell := SCROLLS.find(id) if page == 4 else index - page * 36
		var sheet: Texture2D = SHEETS[page]
		var x := cell % columns
		var y := floori(cell / float(columns))
		var bounds := Rect2(x*209,y*209,209,209)
		if page==4:
			bounds = Rect2(SCROLL_X[x],SCROLL_Y[y],SCROLL_X[x+1]-SCROLL_X[x],SCROLL_Y[y+1]-SCROLL_Y[y])
		elif page==2:
			bounds = Rect2(x*209,RELIC_Y[y],209,RELIC_Y[y+1]-RELIC_Y[y])
		var tile := AtlasTexture.new()
		tile.atlas = sheet
		var scale := sheet.get_size()/1254.0
		tile.region = Rect2(bounds.position*scale,bounds.size*scale).grow(-2)
		tile.filter_clip = true
		_icons[id] = tile
	return _icons[id]


static func tier(id: int) -> int:
	if id in [35,30,179,204,205]: return 3
	if price(id) < 550: return 0
	if price(id) < 2200: return 1
	return 2 if price(id) < 4500 else 3


## Full non-top random pool for the 6.83d squad hunt. Excludes scrolls,
## couriers, consumables, duplicate Power Treads and the top-tier prize slot.
static func random_pool(obtained := []) -> Array:
	var pool := []
	for id in IDS:
		if scroll(id) or id in [187,189] or (id>=195 and id<=203): continue
		if id in [73,74]: continue
		if id in BOSS_PRIZES or id in obtained: continue
		pool.append(id)
	return pool


static func choices(grade: int, rng: RandomNumberGenerator, level := 1, obtained := [], full_pool := false) -> Array:
	var rank := clampi(grade, 0, 3)
	if full_pool:
		var pool := random_pool(obtained)
		var full_result := []
		var count := 2 if rank == 3 else 3
		for i in count:
			# Pool exhaustion falls back to repeats rather than an empty chest.
			if pool.is_empty(): pool = random_pool([])
			full_result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
		if rank == 3:
			var prizes := EARLY_PRIZES if level < 11 else BOSS_PRIZES
			full_result.append(prizes[rng.randi_range(0,prizes.size()-1)])
		return full_result
	var pool := []
	for id in IDS:
		if scroll(id) or id in [187,189] or (id>=195 and id<=203): continue
		# Power Treads can cycle through all three forms. Offer just one copy.
		if id in [73,74]: continue
		var cost := price(id)
		if cost > CHEST_PRICES[rank] and cost <= CHEST_PRICES[rank+1]:
			pool.append(id)
	var result := []
	var count := 2 if rank == 3 else 3
	for i in count:
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	if rank == 3:
		var prizes := EARLY_PRIZES if level < 11 else BOSS_PRIZES
		result.append(prizes[rng.randi_range(0,prizes.size()-1)])
	return result
