extends RefCounted
## Generated from data/dota/game/heroes.json by python tools/dota/heroes.py --write.
## Edit the JSON source. Distances marked with SCALE are rendered in arena pixels.

const SCALE := 0.292
const LEVELS := [[1, 3, 5, 7], [6, 11, 16]]
const SLOT_GROUPS := {"ninja_mage": [0, 1, 2, 3], "wind_hunter": [0, 0, 0, 3]}
const HEROES := {
	"ninja_mage": {"primary": "intel", "str": 18, "str_gain": 1.5, "agi": 16, "agi_gain": 1.5, "intel": 27, "intel_gain": 3.2, "hp": 150.0, "mp": 0.0, "dmg": 16.5, "armor": -1.0, "ias": 100.0, "regen": 0.01, "hp_regen": 0.25, "magic_resist": 0.25, "speed": 295.0, "turn_rate": 16.0, "attack_range": 670.0, "projectile_speed": 1000.0, "attack_period": 1.7, "attack_point": 0.75, "backswing": 1.08},
	"wind_hunter": {"primary": "agi", "str": 15, "str_gain": 2.0, "agi": 20, "agi_gain": 2.9, "intel": 18, "intel_gain": 2.0, "hp": 150.0, "mp": 0.0, "dmg": 18.0, "armor": -1.0, "ias": 100.0, "regen": 0.01, "hp_regen": 0.5, "magic_resist": 0.25, "speed": 305.0, "turn_rate": 32.0, "attack_range": 500.0, "projectile_speed": 1200.0, "attack_period": 1.7, "attack_point": 0.5, "backswing": 0.4},
}

const WAVE_TRAVEL := 800.0 / 1200.0
const WAVE_END := 200.0 * SCALE
const SEAL_DELAY := 0.5
const SEAL_STUN := [1.6, 1.9, 2.2, 2.5]
const BURN_TIME := 10.0
const BURN_MAX := 3
const BURN_SPEED := [0.05, 0.06, 0.07, 0.08]
const STRIKE_DELAY := 0.25
const SCEPTER_REACH := 900.0 * SCALE
const SCEPTER_COST := [280, 420, 640]
const MAGE := [
	{"name": "炎潮", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Fireball.png"), "target": "direction", "behavior": "line_sweep", "windup": 0.45, "power": [110, 180, 250, 320], "cost": [100, 115, 130, 145], "cd": [8.5, 8.5, 8.5, 8.5], "reach": 800.0 * SCALE, "radius": 275.0 * SCALE, "desc": "走入射程并转向，放出逐渐变窄的火浪，沿途每个目标只命中一次。"},
	{"name": "烬光阵", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Explosion.png"), "target": "ground", "behavior": "area_delayed", "windup": 0.45, "power": [120, 160, 200, 240], "cost": [100, 110, 120, 130], "cd": [7.0, 7.0, 7.0, 7.0], "reach": 625.0 * SCALE, "radius": 225.0 * SCALE, "desc": "抬手 0.45 秒，出手后 0.5 秒爆发，眩晕 1.6 至 2.5 秒。"},
	{"name": "余烬", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png"), "target": "passive", "behavior": "embers", "windup": 0.0, "power": [40, 55, 70, 85], "cost": [0, 0, 0, 0], "cd": [0.0, 0.0, 0.0, 0.0], "reach": 0.0 * SCALE, "radius": 0.0 * SCALE, "desc": "每次出手施法叠加攻速和移速，持续 10 秒，最多 3 层。"},
	{"name": "霆火", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png"), "target": "enemy", "behavior": "target_strike", "windup": 0.45, "power": [450, 675, 950], "cost": [280, 420, 680], "cd": [70.0, 60.0, 50.0], "reach": 600.0 * SCALE, "radius": 0.0 * SCALE, "desc": "锁定敌人，出手 0.25 秒后命中。神杖增加射程，改为穿透魔免的纯粹伤害。"},
]

const RANGES := [200.0 * SCALE, 450.0 * SCALE, 700.0 * SCALE]
const RAZE_IDS := ["A0EY", "A0FH", "A0F0"]
const CHARGE_LIMIT := [15, 22, 29, 36]
const CHARGE_DAMAGE := 2
const CHARGE_ON_KILL := 12
const CHARGE_ON_CREEP := 1
const CHARGE_DEATH_LOSS := 0.5
const AURA_RANGE := 900.0 * SCALE
const AURA_REDUCTION := [3, 4, 5, 6]
const NOVA_REACH := 900.0 * SCALE
const NOVA_DURATION := 900.0 / 700.0
const NOVA_DEBUFF := 700.0 * SCALE
const NOVA_INNER := [75, 100, 125]
const NOVA_OUTER := [400, 425, 450]
const NOVA_PER_BLADE := 2
const NOVA_SLOW_TIME := 5.0
const NOVA_MOVE_FACTOR := 0.75
const NOVA_DAMAGE_FACTOR := 0.5
const GALE := {"name": "三重岚", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png"), "target": "facing", "behavior": "gale", "windup": 0.67, "power": [100, 175, 250, 325], "cost": [75, 75, 75, 75], "cd": [10.0, 10.0, 10.0, 10.0], "reach": RANGES[0], "radius": 275.0 * SCALE, "desc": "沿当前朝向，在近、中、远处爆发，共享等级，独立冷却。"}
const GALE_DESCRIPTIONS := ["抬手 0.67 秒，沿面向在前方 200 处爆发。按 Tab 查看落点。", "抬手 0.67 秒，沿面向在前方 450 处爆发。按 Tab 查看落点。", "抬手 0.67 秒，沿面向在前方 700 处爆发。按 Tab 查看落点。"]
const PLUMES := {"name": "蓄羽", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png"), "desc": "正反补蓄 1 羽，击杀英雄蓄 12 羽。每羽加 2 攻，阵亡失去一半。"}
const SHRED := {"name": "破甲风", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Downgrade.png"), "desc": "附近敌方非建筑单位的护甲降低 3 / 4 / 5 / 6 点。"}
const HUNTER := [
	{"name": "近岚", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbPlant.png")},
	{"name": "中岚", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png")},
	{"name": "远岚", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png")},
	{"name": "千羽散", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookDeath.png"), "target": "self", "behavior": "nova", "windup": 1.67, "power": [80, 120, 160], "cost": [150, 175, 200], "cd": [120.0, 110.0, 100.0], "reach": NOVA_REACH, "radius": NOVA_REACH, "desc": "吟唱 1.67 秒，每 2 羽射一道羽刃。附近敌人减速 25%、普攻减半，持续 5 秒。"},
]
