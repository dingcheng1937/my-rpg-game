extends RefCounted

## Core 6.83d item catalog shared by Training Lab and Roguelike Trial.
## Prices and stats follow OpenDotA 6.83d (data/dota/game/items.json & recipes.json).
const CATEGORIES := ["全部", "鞋类", "主动", "法球/输出", "生存/光环"]

const ITEMS := {
	"boots": {
		"name": "速度之靴", "cat": "鞋类", "tier": 1, "price": 450, "parts": [],
		"mods": {"speed": 50.0},
		"desc": "移速 +50。升级相位、秘法、动力鞋的基础件。",
		"war3": "udg_ItemIdx_BootsOfSpeed",
	},
	"wand": {
		"name": "魔杖", "cat": "主动", "tier": 1, "price": 500, "parts": [],
		"mods": {"str": 3, "agi": 3, "int": 3},
		"active": {"target": "self", "cost": 0.0, "cd": 13.0, "reach": 0.0},
		"desc": "全属性 +3。敌方施法储能（上限 17），主动每层回复 15 生命与魔法。",
		"war3": "udg_ItemIdx_MagicWand",
	},
	"bracer": {
		"name": "护腕", "cat": "生存/光环", "tier": 1, "price": 525, "parts": [],
		"mods": {"str": 6, "agi": 3, "int": 3, "dmg": 3.0},
		"desc": "力量 +6、敏智 +3、攻击 +3。前期性价比撑血件。",
		"war3": "udg_ItemIdx_Bracer",
	},
	"phase": {
		"name": "相位鞋", "cat": "鞋类", "tier": 2, "price": 1350, "parts": ["boots"],
		"mods": {"speed": 50.0, "dmg": 24.0},
		"active": {"target": "self", "cost": 0.0, "cd": 8.0, "reach": 0.0},
		"desc": "移速 +50、攻击 +24。主动：4 秒内移速 +16% 且无视碰撞。",
		"war3": "udg_ItemIdx_PhaseBoots",
	},
	"treads": {
		"name": "动力鞋", "cat": "鞋类", "tier": 2, "price": 1400, "parts": ["boots"],
		"mods": {"speed": 50.0, "ias": 30.0},
		"active": {"target": "self", "cost": 0.0, "cd": 0.0, "reach": 0.0},
		"desc": "移速 +50、攻速 +30。主动切换力量 / 敏捷 / 智力 +8。",
		"war3": "udg_ItemIdx_PowerTreadsStr",
	},
	"arcane": {
		"name": "秘法鞋", "cat": "鞋类", "tier": 2, "price": 1450, "parts": ["boots"],
		"mods": {"speed": 55.0, "mp": 250.0},
		"active": {"target": "self", "cost": 35.0, "cd": 55.0, "reach": 0.0},
		"desc": "移速 +55、魔法 +250。主动：为周围友军回复 135 点魔法。",
		"war3": "udg_ItemIdx_ArcaneBoots",
	},
	"hood": {
		"name": "挑战头巾", "cat": "生存/光环", "tier": 2, "price": 2125, "parts": [],
		"mods": {"resist": 0.30, "hp_regen": 9.0},
		"desc": "魔法抗性 +30%（叠乘）、生命回复 +9/秒。",
		"war3": "udg_ItemIdx_HoodOfDefiance",
	},
	"blademail": {
		"name": "刃甲", "cat": "主动", "tier": 2, "price": 2200, "parts": [],
		"mods": {"dmg": 22.0, "armor": 6.0, "int": 10},
		"active": {"target": "self", "cost": 25.0, "cd": 17.0, "reach": 0.0},
		"desc": "攻击 +22、护甲 +6、智力 +10。主动：4.5 秒反弹 100% 实际承伤。",
		"war3": "udg_ItemIdx_BladeMail",
	},
	"vanguard": {
		"name": "先锋盾", "cat": "生存/光环", "tier": 2, "price": 2225, "parts": [],
		"mods": {"hp": 250.0, "hp_regen": 6.0, "block": 40.0},
		"desc": "生命 +250、回血 +6/秒。80% 概率格挡普攻（近战 40 / 远程 20）。",
		"war3": "udg_ItemIdx_VanguardMelee",
	},
	"blink": {
		"name": "闪烁匕首", "cat": "主动", "tier": 2, "price": 2250, "parts": [],
		"mods": {},
		"active": {"target": "ground", "cost": 0.0, "cd": 12.0, "reach": 1200.0},
		"desc": "瞬间闪烁最多 1200 距离（超距落至 960）。受英雄伤害后禁用 3 秒。",
		"war3": "udg_ItemIdx_BlinkDagger",
	},
	"force": {
		"name": "原力法杖", "cat": "主动", "tier": 2, "price": 2250, "parts": [],
		"mods": {"int": 10, "hp_regen": 3.0},
		"active": {"target": "any", "cost": 25.0, "cd": 20.0, "reach": 800.0},
		"desc": "智力 +10、回血 +3/秒。主动：将目标沿朝向推动 600 距离。",
		"war3": "udg_ItemIdx_ForceStaff",
	},
	"mek": {
		"name": "梅肯斯姆", "cat": "生存/光环", "tier": 2, "price": 2300, "parts": [],
		"mods": {"str": 5, "agi": 5, "int": 5, "armor": 5.0, "hp_regen": 4.0},
		"active": {"target": "self", "cost": 225.0, "cd": 45.0, "reach": 0.0},
		"desc": "全属性 +5、护甲 +5、回血 +4。主动：750 范围友军回复 250 生命并 +2 护甲。",
		"war3": "udg_ItemIdx_Mekansm",
	},
	"dagon": {
		"name": "达贡之神力 I", "cat": "主动", "tier": 2, "price": 2720, "parts": [],
		"mods": {"int": 13, "str": 3, "agi": 3, "dmg": 9.0},
		"active": {"target": "unit", "cost": 180.0, "cd": 35.0, "reach": 600.0},
		"desc": "智力 +13、力敏 +3、攻击 +9。主动：对单体瞬间造成 400 魔法伤害。",
		"war3": "udg_ItemIdx_Dagon1",
	},
	"maelstrom": {
		"name": "漩涡", "cat": "法球/输出", "tier": 2, "price": 2800, "parts": [],
		"mods": {"dmg": 24.0, "ias": 25.0},
		"desc": "攻击 +24、攻速 +25。普攻 25% 触发 120 魔法伤害连锁闪电（4 次弹射）。",
		"war3": "udg_ItemIdx_Maelstrom",
	},
	"eul": {
		"name": "Eul 的神圣法杖", "cat": "主动", "tier": 2, "price": 2850, "parts": [],
		"mods": {"int": 10, "mana_pct": 1.5, "speed": 40.0},
		"active": {"target": "any", "cost": 175.0, "cd": 23.0, "reach": 700.0},
		"desc": "智力 +10、回蓝 +150%、移速 +40。吹起敌方或自己 2.5 秒并弱驱散，敌落地受 50 魔伤。",
		"war3": "udg_ItemIdx_EulsScepter",
	},
	"diffusal": {
		"name": "净魂之刃", "cat": "法球/输出", "tier": 3, "price": 3150, "parts": [],
		"mods": {"agi": 20, "int": 6},
		"active": {"target": "any", "cost": 0.0, "cd": 8.0, "reach": 600.0},
		"desc": "敏捷 +20、智力 +6。普攻烧蓝 25 并追加等额物伤；主动净化驱散并减速 4 秒。",
		"war3": "udg_ItemIdx_DiffusalBlade1",
	},
	"pipe": {
		"name": "洞察烟斗", "cat": "生存/光环", "tier": 3, "price": 3525, "parts": ["hood"],
		"mods": {"resist": 0.30, "hp_regen": 13.0},
		"active": {"target": "self", "cost": 100.0, "cd": 60.0, "reach": 0.0},
		"desc": "魔抗 +30%（叠乘）、回血 +13。主动：为周围友军提供 400 点魔法护盾，持续 12 秒。",
		"war3": "udg_ItemIdx_PipeOfInsight",
	},
	"bkb": {
		"name": "黑皇杖", "cat": "主动", "tier": 3, "price": 3975, "parts": [],
		"mods": {"str": 10, "dmg": 24.0},
		"active": {"target": "self", "cost": 0.0, "cd": 80.0, "reach": 0.0},
		"desc": "力量 +10、攻击 +24。主动：弱驱散并获得魔免 10 至 5 秒（每次使用递减 1 秒）。",
		"war3": "udg_ItemIdx_BlackKingBar10",
	},
	"deso": {
		"name": "黯灭", "cat": "法球/输出", "tier": 3, "price": 4100, "parts": [],
		"mods": {"dmg": 60.0},
		"desc": "攻击 +60。普攻降低目标 7 点护甲，持续 15 秒。",
		"war3": "udg_ItemIdx_StygianDesolator",
	},
	"orchid": {
		"name": "紫苑", "cat": "主动", "tier": 3, "price": 4125, "parts": [],
		"mods": {"int": 25, "ias": 30.0, "dmg": 30.0, "mana_pct": 1.5},
		"active": {"target": "unit", "cost": 100.0, "cd": 18.0, "reach": 900.0},
		"desc": "智力 +25、攻速 +30、攻击 +30。主动沉默 5 秒，结束时追加期间 30% 承伤。",
		"war3": "udg_ItemIdx_OrchidMalevolence",
	},
	"scepter": {
		"name": "阿哈利姆神杖", "cat": "生存/光环", "tier": 3, "price": 4200, "parts": [],
		"mods": {"str": 10, "agi": 10, "int": 10, "hp": 200.0, "mp": 150.0},
		"desc": "全属性 +10、生命 +200、魔法 +150，并强化对应英雄的终极技能。",
		"war3": "udg_ItemIdx_AghanimsScepterBasic",
	},
	"bfury": {
		"name": "狂战斧", "cat": "法球/输出", "tier": 3, "price": 4350, "parts": [],
		"mods": {"dmg": 65.0, "hp_regen": 6.0, "mana_pct": 1.5, "cleave": 0.35},
		"desc": "攻击 +65、回血 +6、回蓝 +150%。近战普攻对 250 范围造成 35% 纯粹分裂。",
		"war3": "udg_ItemIdx_BattleFury",
	},
	"ethereal": {
		"name": "虚灵之刃", "cat": "主动", "tier": 4, "price": 4900, "parts": [],
		"mods": {"agi": 40, "str": 10, "int": 10},
		"active": {"target": "any", "cost": 150.0, "cd": 30.0, "reach": 800.0},
		"desc": "敏捷 +40、力智 +10。弹道造成 75+2×主属性 魔伤，并使目标虚无（+40% 受魔伤）3 秒。",
		"war3": "udg_ItemIdx_EtherealBlade",
	},
	"shiva": {
		"name": "希瓦的守护", "cat": "生存/光环", "tier": 4, "price": 5060, "parts": [],
		"mods": {"int": 30, "armor": 15.0},
		"active": {"target": "self", "cost": 100.0, "cd": 30.0, "reach": 0.0},
		"desc": "智力 +30、护甲 +15，光环降敌 40 攻速。主动冰爆 900 范围 200 魔伤并减速 40%。",
		"war3": "udg_ItemIdx_ShivasGuard",
	},
	"linken": {
		"name": "林肯法球", "cat": "生存/光环", "tier": 4, "price": 5175, "parts": [],
		"mods": {"str": 15, "agi": 15, "int": 15, "hp_regen": 6.0, "mana_pct": 1.5, "dmg": 10.0},
		"desc": "全属性 +15、攻击 +10、回血 +6。每 17 秒自动抵挡一次敌方单体指向法术。",
		"war3": "udg_ItemIdx_LinkensSphere",
	},
	"refresher": {
		"name": "刷新球", "cat": "主动", "tier": 4, "price": 5225, "parts": [],
		"mods": {"hp_regen": 5.0, "mana_pct": 2.0, "dmg": 40.0, "int": 6, "ias": 10.0},
		"active": {"target": "self", "cost": 375.0, "cd": 195.0, "reach": 0.0},
		"desc": "攻击 +40、智力 +6、回血 +5。主动重置所有英雄技能与其他装备冷却。",
		"war3": "udg_ItemIdx_RefresherOrb",
	},
	"heart": {
		"name": "恐鳌之心", "cat": "生存/光环", "tier": 4, "price": 5500, "parts": [],
		"mods": {"str": 40, "hp": 300.0},
		"desc": "力量 +40、生命 +300。脱战（近战 4 秒 / 远程 6 秒）每秒回复 2% 最大生命。",
		"war3": "udg_ItemIdx_HeartOfTarrasque",
	},
	"hex": {
		"name": "邪恶镰刀", "cat": "主动", "tier": 4, "price": 5675, "parts": [],
		"mods": {"int": 35, "str": 10, "agi": 10, "mana_pct": 1.5},
		"active": {"target": "unit", "cost": 100.0, "cd": 35.0, "reach": 800.0},
		"desc": "智力 +35、力敏 +10、回蓝 +150%。主动将敌方变羊 3.5 秒，禁用普攻与施法。",
		"war3": "udg_ItemIdx_GuinsoosScythe",
	},
	"mjollnir": {
		"name": "雷神之锤", "cat": "法球/输出", "tier": 4, "price": 5700, "parts": ["maelstrom"],
		"mods": {"dmg": 24.0, "ias": 80.0},
		"active": {"target": "ally", "cost": 50.0, "cd": 35.0, "reach": 800.0},
		"desc": "攻击 +24、攻速 +80。普攻 25% 触发 150 连锁闪电（8 次）；主动静电护盾受击反电。",
		"war3": "udg_ItemIdx_Mjollnir",
	},
	"daedalus": {
		"name": "代达罗斯之殇", "cat": "法球/输出", "tier": 4, "price": 5750, "parts": [],
		"mods": {"dmg": 81.0, "crit_chance": 0.25, "crit_mult": 2.4},
		"desc": "攻击 +81。普攻 25% 概率造成 240% 暴击伤害。",
		"war3": "udg_ItemIdx_BurizaDoKyanon",
	},
	"butterfly": {
		"name": "蝴蝶", "cat": "法球/输出", "tier": 4, "price": 6000, "parts": [],
		"mods": {"agi": 30, "dmg": 30.0, "ias": 30.0, "evade": 0.35},
		"desc": "敏捷 +30、攻击 +30、攻速 +30、闪避 +35%。",
		"war3": "udg_ItemIdx_ButterflyActive",
	},
	"satanic": {
		"name": "撒旦之邪力", "cat": "生存/光环", "tier": 4, "price": 6150, "parts": [],
		"mods": {"str": 25, "dmg": 20.0, "armor": 5.0, "leech": 0.25},
		"active": {"target": "self", "cost": 0.0, "cd": 35.0, "reach": 0.0},
		"desc": "力量 +25、攻击 +20、护甲 +5、25% 吸血。主动 3.5 秒额外获得 175% 普攻吸血。",
		"war3": "udg_ItemIdx_Satanic",
	},
	"dagon5": {
		"name": "达贡之神力 V", "cat": "主动", "tier": 4, "price": 7720, "parts": ["dagon"],
		"mods": {"int": 25, "str": 3, "agi": 3, "dmg": 9.0},
		"active": {"target": "unit", "cost": 180.0, "cd": 15.0, "reach": 800.0},
		"desc": "智力 +25、力敏 +3、攻击 +9。主动：800 距离瞬间造成 800 魔法伤害。",
		"war3": "udg_ItemIdx_Dagon5",
	},
}

const ORDER := [
	"boots", "wand", "bracer",
	"phase", "treads", "arcane", "hood", "blademail", "vanguard", "blink", "force", "mek", "dagon", "maelstrom", "eul",
	"diffusal", "pipe", "bkb", "deso", "orchid", "scepter", "bfury",
	"ethereal", "shiva", "linken", "refresher", "heart", "hex", "mjollnir", "daedalus", "butterfly", "satanic", "dagon5",
]


static func list(cat := "全部") -> Array:
	var out := []
	for id in ORDER:
		if cat == "全部" or ITEMS[id].cat == cat:
			out.append(id)
	return out


static func upgrade_cost(item_id: String, owned: Array) -> Dictionary:
	var def: Dictionary = ITEMS[item_id]
	var total: int = int(def.price)
	var consumed := []
	var pool := owned.duplicate()
	for part in def.parts:
		var idx := pool.find(part)
		if idx >= 0:
			pool.remove_at(idx)
			consumed.append(part)
			total -= int(ITEMS[part].price)
	return {"cost": maxi(0, total), "consumed": consumed}
