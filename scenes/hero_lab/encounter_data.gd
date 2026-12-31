extends RefCounted

## 6.83d neutral creep, lane creep, and hero boss encounter catalog for Roguelike Trial.
const CREEPS := {
	"melee_creep": {
		"name": "近战兵", "hp": 550.0, "dmg": 21.0, "armor": 2.0, "resist": 0.0,
		"reach": 128.0, "speed": 300.0, "bat": 1.0, "gold": 43, "xp": 62, "immune": false,
	},
	"ranged_creep": {
		"name": "远程兵", "hp": 320.0, "dmg": 24.0, "armor": 0.0, "resist": 0.0,
		"reach": 500.0, "speed": 300.0, "bat": 1.0, "gold": 48, "xp": 41, "immune": false,
	},
	"kobold_leader": {
		"name": "狗头人长官", "hp": 640.0, "dmg": 28.0, "armor": 2.0, "resist": 0.0,
		"reach": 128.0, "speed": 325.0, "bat": 1.25, "gold": 58, "xp": 75, "immune": false,
		"aura": "speed",
	},
	"troll_priest": {
		"name": "森林巨魔牧师", "hp": 520.0, "dmg": 25.0, "armor": 0.0, "resist": 0.0,
		"reach": 500.0, "speed": 295.0, "bat": 1.35, "gold": 68, "xp": 85, "immune": false,
		"spell": "heal", "cd": 5.5, "windup": 0.55,
	},
	"centaur_courser": {
		"name": "半人马猎手", "hp": 620.0, "dmg": 29.0, "armor": 2.0, "resist": 0.0,
		"reach": 128.0, "speed": 310.0, "bat": 1.3, "gold": 56, "xp": 70, "immune": false,
	},
	"centaur_khan": {
		"name": "半人马可汗", "hp": 1150.0, "dmg": 52.0, "armor": 4.0, "resist": 0.0,
		"reach": 140.0, "speed": 310.0, "bat": 1.5, "gold": 125, "xp": 165, "immune": false,
		"spell": "stomp", "cd": 8.5, "windup": 0.6,
	},
	"hellbear": {
		"name": "地狱熊怪", "hp": 1080.0, "dmg": 54.0, "armor": 4.0, "resist": 0.0,
		"reach": 140.0, "speed": 315.0, "bat": 1.35, "gold": 130, "xp": 170, "immune": false,
		"spell": "clap", "cd": 9.0, "windup": 0.5,
	},
	"satyr_tormenter": {
		"name": "萨特苦难使者", "hp": 1120.0, "dmg": 50.0, "armor": 1.0, "resist": 0.0,
		"reach": 320.0, "speed": 300.0, "bat": 1.45, "gold": 135, "xp": 175, "immune": false,
		"spell": "shockwave", "cd": 7.5, "windup": 0.45,
	},
	"wildkin": {
		"name": "枭兽撕裂者", "hp": 980.0, "dmg": 46.0, "armor": 5.0, "resist": 0.0,
		"reach": 140.0, "speed": 305.0, "bat": 1.35, "gold": 115, "xp": 150, "immune": false,
		"aura": "armor",
	},
	"black_dragon": {
		"name": "远古黑龙", "hp": 1950.0, "dmg": 78.0, "armor": 5.0, "resist": 0.0,
		"reach": 380.0, "speed": 290.0, "bat": 1.5, "gold": 230, "xp": 280, "immune": true,
		"spell": "fireball", "cd": 8.5, "windup": 0.65,
	},
	"granite_golem": {
		"name": "远古花岗岩傀儡", "hp": 1700.0, "dmg": 65.0, "armor": 8.0, "resist": 0.0,
		"reach": 150.0, "speed": 270.0, "bat": 1.5, "gold": 190, "xp": 235, "immune": true,
	},
}

const MID_BOSSES := [
	{"code": "H004", "lv": 9, "items": ["arcane", "eul"], "title": "秀逗魔导士 · 试炼考官"},
	{"code": "Opgh", "lv": 9, "items": ["phase", "vanguard"], "title": "斧王 · 铁血先锋"},
	{"code": "Hjai", "lv": 9, "items": ["arcane", "hood"], "title": "水晶室女 · 霜原守卫"},
	{"code": "U00K", "lv": 9, "items": ["arcane", "blademail"], "title": "沙王 · 裂地伏兵"},
	{"code": "N00B", "lv": 9, "items": ["treads", "eul"], "title": "仙女龙 · 幻梦游侠"},
]

const HIGH_BOSSES := [
	{"code": "UC18", "lv": 15, "items": ["arcane", "dagon", "hood"], "title": "恶魔巫师 · 裂魂术士"},
	{"code": "Hmbr", "lv": 15, "items": ["arcane", "eul", "scepter"], "title": "宙斯 · 雷霆裁决"},
	{"code": "Ewar", "lv": 15, "items": ["phase", "deso", "vanguard"], "title": "幻影刺客 · 暗影死神"},
	{"code": "Ofar", "lv": 15, "items": ["arcane", "mek", "shiva"], "title": "潮汐猎人 · 深海巨兽"},
]

const FINAL_BOSSES := [
	{"code": "Nfir", "lv": 20, "items": ["treads", "eul", "bkb", "deso"], "souls": 36, "title": "影魔 · 满魂魔王"},
	{"code": "H004", "lv": 20, "items": ["arcane", "scepter", "ethereal", "eul"], "title": "秀逗魔导士 · 炽焰宗师"},
	{"code": "H00S", "lv": 20, "items": ["treads", "orchid", "shiva", "linken"], "title": "风暴之灵 · 苍穹闪电"},
	{"code": "Opgh", "lv": 20, "items": ["phase", "blademail", "heart", "shiva"], "title": "斧王 · 终焉斩首者"},
]

## 8 stages across 3 acts. Each stage tests a distinct tactical aspect of 6.83d combat.
const STAGES := [
	{
		"act": 1, "name": "第 1 关 · 林道前哨", "kind": "normal", "clear_gold": 480, "clear_xp": 260,
		"creeps": ["melee_creep", "melee_creep", "ranged_creep", "kobold_leader"],
		"hint": "基础补刀与清兵热身，击杀狗头人长官解除敌方移速光环。",
	},
	{
		"act": 1, "name": "第 2 关 · 巨魔营地", "kind": "normal", "clear_gold": 620, "clear_xp": 380,
		"creeps": ["centaur_courser", "centaur_courser", "troll_priest", "ranged_creep"],
		"hint": "巨魔牧师会读条治疗队友，优先集火或用控制打断。",
	},
	{
		"act": 1, "name": "第 3 关 · 野怪双首领", "kind": "elite", "clear_gold": 850, "clear_xp": 560,
		"creeps": ["centaur_khan", "hellbear", "troll_priest"],
		"hint": "注意半人马可汗的战争践踏与熊怪雷霆一击预警圈，及时走位或打断。",
	},
	{
		"act": 1, "name": "第 4 关 · 幕底英雄首领", "kind": "boss", "clear_gold": 1250, "clear_xp": 820,
		"creeps": ["melee_creep", "ranged_creep"], "boss_pool": "mid",
		"hint": "6.83d 敌方英雄首领登场，会释放真实技能与核心装备。",
	},
	{
		"act": 2, "name": "第 5 关 · 萨特与枭兽群", "kind": "normal", "clear_gold": 1150, "clear_xp": 950,
		"creeps": ["satyr_tormenter", "satyr_tormenter", "wildkin", "troll_priest"],
		"hint": "躲避萨特冲击波直线弹道，破除枭兽护甲光环并防止牧师续命。",
	},
	{
		"act": 2, "name": "第 6 关 · 远古龙巢", "kind": "elite", "clear_gold": 1500, "clear_xp": 1250,
		"creeps": ["black_dragon", "granite_golem", "satyr_tormenter"],
		"hint": "远古黑龙与傀儡自带魔免，考验普攻、纯粹伤害、减甲或无视魔免技能。",
	},
	{
		"act": 3, "name": "第 7 关 · 高阶精英战", "kind": "elite", "clear_gold": 1850, "clear_xp": 1600,
		"creeps": ["centaur_khan", "hellbear"], "boss_pool": "high",
		"hint": "高阶敌方英雄配合野怪双控，善用 BKB、林肯、风杖或刷新连招反制。",
	},
	{
		"act": 3, "name": "第 8 关 · 6.83d 终局试炼", "kind": "final", "clear_gold": 2500, "clear_xp": 0,
		"creeps": ["centaur_khan", "troll_priest"], "boss_pool": "final",
		"hint": "满编神装 6.83d 终局 Boss，击败全体敌人即通关本轮试炼。",
	},
]
