# 自动生成，勿手改。来源 design/wave_trial/*.csv  生成器 tools/wave_trial/gen_data.gd
extends RefCounted

const HEROES := {
	"ninja_mage": {"base": {"armor": 2.3, "dmg": 57.0, "hp": 625.0, "ias": 123.0, "leech": 0.0, "mp": 559.0, "range": 290.0, "regen": 3.0, "speed": 148.0, "spell": 1.0}, "bolt_speed": 540.0, "growth": {"armor": 0.2, "dmg": 3.0, "hp": 30.0, "ias": 1.5, "mp": 40.0}, "name": "烬林术士", "scale": 4.0, "skill_levels": [3, 1, 1, 1], "skills": ["tidal_wave", "light_seal", "crit", "thunder"], "start_level": 6, "tex": {"attack": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Attack.png"), "face": preload("res://Sprites/Actor/Characters/NinjaMageOrange/Faceset.png"), "idle": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Idle.png"), "walk": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Walk.png")}, "title": "远程法师"},
	"wind_hunter": {"base": {"armor": 2.0, "dmg": 46.0, "hp": 590.0, "ias": 142.0, "leech": 0.0, "mp": 445.0, "range": 312.0, "regen": 3.5, "speed": 164.0, "spell": 1.0}, "bolt_speed": 630.0, "growth": {"armor": 0.2, "dmg": 3.0, "hp": 26.0, "ias": 1.5, "mp": 32.0}, "name": "赤羽游侠", "scale": 4.0, "skill_levels": [3, 1, 1, 1], "skills": ["wind_arrow", "haste", "crit", "spring_heal"], "start_level": 6, "tex": {"attack": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Attack.png"), "face": preload("res://Sprites/Actor/Characters/Hunter/Faceset.png"), "idle": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Idle.png"), "walk": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Walk.png")}, "title": "追风射手"},
}

const SKILLS := {
	"crit": {"behavior": "passive_crit", "cast_range": 0.0, "cd": [0.0, 0.0, 0.0, 0.0], "cost": [0, 0, 0, 0], "desc": "普攻有 {power}% 概率造成 {mult} 倍伤害", "fx": "", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png"), "level_req": [1, 1, 1, 1], "name": "暴击", "params": {"mult": [2.0, 2.0, 2.0, 2.0]}, "power": [10, 16, 22, 28], "sfx": null, "target": "passive", "windup": 0.0},
	"haste": {"behavior": "self_buff", "cast_range": 0.0, "cd": [12.0, 12.0, 12.0, 12.0], "cost": [60, 65, 70, 75], "desc": "攻速提高 {amount} 点，持续 {duration} 秒", "fx": "buff", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png"), "level_req": [1, 1, 1, 1], "name": "疾风", "params": {"amount": [40.0, 55.0, 70.0, 85.0], "duration": [5.0, 5.0, 5.0, 5.0], "stat": "ias"}, "power": [0, 0, 0, 0], "sfx": preload("res://Audio/Sounds/Magic & Skill/Magic4.wav"), "target": "self", "windup": 0.15},
	"light_seal": {"behavior": "area_delayed", "cast_range": 300.0, "cd": [7.0, 7.0, 7.0, 7.0], "cost": [100, 110, 120, 130], "desc": "延迟 {delay} 秒 · {power} 伤害并眩晕 {stun} 秒", "fx": "seal", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Explosion.png"), "level_req": [1, 1, 1, 1], "name": "光阵", "params": {"delay": [0.5, 0.5, 0.5, 0.5], "radius": [90.0, 90.0, 90.0, 90.0], "stun": [1.6, 1.9, 2.2, 2.5]}, "power": [120, 160, 200, 240], "sfx": preload("res://Audio/Sounds/Magic & Skill/Magic3.wav"), "target": "ground", "windup": 0.45},
	"spring_heal": {"behavior": "heal", "cast_range": 0.0, "cd": [24.0, 21.0, 18.0], "cost": [165, 200, 245], "desc": "为自己恢复 {power} 点生命", "fx": "heal", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png"), "level_req": [1, 11, 16], "name": "回春", "params": {}, "power": [240, 365, 520], "sfx": preload("res://Audio/Sounds/Magic & Skill/Heal2.wav"), "target": "self", "windup": 0.25},
	"thunder": {"behavior": "target_strike", "cast_range": 288.0, "cd": [70.0, 60.0, 50.0], "cost": [280, 420, 680], "desc": "锁定一个敌人 · 造成 {power} 点法术伤害", "fx": "strike", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookThunder.png"), "level_req": [1, 11, 16], "name": "落雷", "params": {"delay": [0.25, 0.25, 0.25]}, "power": [450, 675, 950], "sfx": preload("res://Audio/Sounds/Elemental/Explosion3.wav"), "target": "enemy", "windup": 0.45},
	"tidal_wave": {"behavior": "line_sweep", "cast_range": 0.0, "cd": [8.5, 8.5, 8.5, 8.5], "cost": [100, 115, 130, 145], "desc": "直线穿透 · 造成 {power} 点法术伤害", "fx": "wave", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/WaterCanon.png"), "level_req": [1, 1, 1, 1], "name": "潮汐波", "params": {"duration": [0.45, 0.45, 0.45, 0.45], "length": [460.0, 460.0, 460.0, 460.0], "width": [58.0, 58.0, 58.0, 58.0]}, "power": [110, 180, 250, 320], "sfx": preload("res://Audio/Sounds/Magic & Skill/Magic1.wav"), "target": "direction", "windup": 0.45},
	"wind_arrow": {"behavior": "projectile", "cast_range": 540.0, "cd": [5.5, 5.5, 5.5, 5.5], "cost": [70, 85, 100, 115], "desc": "穿透 {pierce} 名敌人 · 每个目标 {power} 点伤害", "fx": "projectile", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png"), "level_req": [1, 1, 1, 1], "name": "穿林箭", "params": {"pierce": [2, 2, 2, 2], "radius": [24.0, 24.0, 24.0, 24.0], "speed": [720.0, 720.0, 720.0, 720.0]}, "power": [90, 155, 220, 285], "sfx": preload("res://Audio/Sounds/Magic & Skill/Magic2.wav"), "target": "direction", "windup": 0.28},
}

const ENEMIES := {
	"boss": {"ability": "slam", "ability_params": {"dmg": [196.0, 340.0, 410.0], "first": 3.2, "interval": 4.8, "radius": 105.0, "telegraph": 1.35}, "armor": 5.0, "attack": "melee", "attack_time": 1.75, "bar_lift": 114.0, "bolt_speed": 0.0, "center_y": 48.0, "dmg": 78.0, "easy_growth": 0.0, "hover": 0.0, "hp": 1950.0, "hp_by_wave": [1950.0, 1950.0, 1950.0, 1950.0, 2850.0], "name": "赤甲统领", "pick_radius": 60.0, "reach": 62.0, "recovery": 1.4, "reward": 320, "scale": 2.5, "spacing": 51.0, "speed": 45.0, "sprite_mode": "boss", "tex": {"attack_left": preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackLeft.png"), "attack_right": preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackRight.png"), "charge_left": preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeLeft.png"), "charge_right": preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeRight.png"), "idle": preload("res://Sprites/Actor/Boss/GiantRedSamurai/Idle.png"), "walk": preload("res://Sprites/Actor/Boss/GiantRedSamurai/Walk.png")}, "threat": 9, "windup": 0.57},
	"dragon": {"ability": "", "ability_params": {}, "armor": 1.0, "attack": "ranged", "attack_time": 2.25, "bar_lift": 59.0, "bolt_speed": 232.0, "center_y": 22.0, "dmg": 22.0, "easy_growth": 0.13, "hover": 0.0, "hp": 154.0, "hp_by_wave": [154.0, 224.0, 256.0, 280.0, 320.0], "name": "幼龙", "pick_radius": 34.0, "reach": 192.0, "recovery": 1.9, "reward": 48, "scale": 3.0, "spacing": 33.0, "speed": 47.0, "sprite_mode": "grid", "tex": {"grid": preload("res://Sprites/Actor/Monsters/Dragon/SpriteSheet.png")}, "threat": 2, "windup": 0.35},
	"eye": {"ability": "", "ability_params": {}, "armor": 3.0, "attack": "melee", "attack_time": 1.85, "bar_lift": 65.0, "bolt_speed": 0.0, "center_y": 22.0, "dmg": 37.0, "easy_growth": 0.13, "hover": 6.0, "hp": 342.0, "hp_by_wave": [342.0, 396.0, 480.0, 550.0, 605.0], "name": "独眼卫兵", "pick_radius": 34.0, "reach": 47.0, "recovery": 1.5, "reward": 69, "scale": 3.0, "spacing": 33.0, "speed": 41.0, "sprite_mode": "grid", "tex": {"grid": preload("res://Sprites/Actor/Monsters/Eye/Eye.png")}, "threat": 4, "windup": 0.35},
	"mouse": {"ability": "", "ability_params": {}, "armor": 0.0, "attack": "melee", "attack_time": 1.55, "bar_lift": 65.0, "bolt_speed": 0.0, "center_y": 22.0, "dmg": 17.0, "easy_growth": 0.13, "hover": 0.0, "hp": 110.0, "hp_by_wave": [110.0, 160.0, 176.0, 188.0, 200.0], "name": "鼠兵", "pick_radius": 34.0, "reach": 36.0, "recovery": 1.2000000000000002, "reward": 26, "scale": 3.5, "spacing": 33.0, "speed": 69.0, "sprite_mode": "grid", "tex": {"grid": preload("res://Sprites/Actor/Monsters/Mouse/SpriteSheet.png")}, "threat": 1, "windup": 0.35},
	"rex": {"ability": "", "ability_params": {}, "armor": 2.0, "attack": "melee", "attack_time": 1.65, "bar_lift": 59.0, "bolt_speed": 0.0, "center_y": 22.0, "dmg": 29.0, "easy_growth": 0.13, "hover": 0.0, "hp": 215.0, "hp_by_wave": [215.0, 324.0, 366.0, 416.0, 460.0], "name": "灰霸王龙", "pick_radius": 34.0, "reach": 40.0, "recovery": 1.2999999999999998, "reward": 43, "scale": 3.0, "spacing": 33.0, "speed": 53.0, "sprite_mode": "grid", "tex": {"grid": preload("res://Sprites/Actor/Monsters/Grey Trex/SpriteSheet.png")}, "threat": 3, "windup": 0.35},
	"slime": {"ability": "", "ability_params": {}, "armor": 1.0, "attack": "ranged", "attack_time": 2.1, "bar_lift": 65.0, "bolt_speed": 210.0, "center_y": 22.0, "dmg": 19.0, "easy_growth": 0.13, "hover": 0.0, "hp": 155.0, "hp_by_wave": [155.0, 190.0, 225.0, 250.0, 290.0], "name": "水滴史莱姆", "pick_radius": 34.0, "reach": 145.0, "recovery": 1.6500000000000001, "reward": 34, "scale": 3.5, "spacing": 33.0, "speed": 55.0, "sprite_mode": "grid", "tex": {"grid": preload("res://Sprites/Actor/Monsters/Slime/Slime.png")}, "threat": 2, "windup": 0.45},
}

const WAVES := [
	{"enemies": ["mouse", "mouse", "rex", "mouse", "mouse", "rex"], "hard_hp_scale": 1.0, "hit_scale": 1.0, "index": 1, "name": "林间伏击", "reinforce": 1.85},
	{"enemies": ["mouse", "dragon", "rex", "mouse", "dragon", "rex", "mouse", "dragon"], "hard_hp_scale": 1.06, "hit_scale": 1.06, "index": 2, "name": "龙群来袭", "reinforce": 1.6},
	{"enemies": ["eye", "mouse", "mouse", "rex", "dragon", "rex", "dragon", "eye"], "hard_hp_scale": 1.1, "hit_scale": 1.15, "index": 3, "name": "独眼卫队", "reinforce": 1.4},
	{"enemies": ["dragon", "eye", "mouse", "rex", "mouse", "eye", "rex", "dragon", "eye", "dragon"], "hard_hp_scale": 1.12, "hit_scale": 1.35, "index": 4, "name": "古林围猎", "reinforce": 1.05},
	{"enemies": ["boss", "rex", "mouse", "mouse", "dragon", "rex", "eye"], "hard_hp_scale": 1.15, "hit_scale": 1.38, "index": 5, "name": "赤甲统领", "reinforce": 1.1},
]

const ITEMS := [
	{"desc": "+24 普攻", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Kunai.png"), "id": "sword", "name": "短剑", "price": 165, "mods": {"dmg": 24.0}, "triggers": {}},
	{"desc": "+35 攻速 · +18 移速", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Boot.png"), "id": "boots", "name": "疾风靴", "price": 205, "mods": {"ias": 35.0, "speed": 18.0}, "triggers": {}},
	{"desc": "+175 生命 · +5 护甲", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Armor.png"), "id": "armor", "name": "守卫甲", "price": 190, "mods": {"armor": 5.0, "hp": 175.0}, "triggers": {}},
	{"desc": "+180 法力 · 每秒回 4", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Ring.png"), "id": "ring", "name": "聚魔环", "price": 185, "mods": {"mp": 180.0, "regen": 4.0}, "triggers": {}},
	{"desc": "普攻吸血 15%", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Amulet.png"), "id": "amulet", "name": "赤色吊坠", "price": 235, "mods": {"leech": 0.15}, "triggers": {}},
	{"desc": "法伤 +25% · 法吸 8%", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookDarkness.png"), "id": "book", "name": "秘法书", "price": 190, "mods": {"spell": 0.25}, "triggers": {"spell_leech": 0.08}},
]

const BOONS := [
	{"desc": "攻速 +36，移速 +12", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookWind.png"), "id": "wind", "mods": {"ias": 36.0, "speed": 12.0}, "name": "追风", "triggers": {}},
	{"desc": "普攻伤害 +25", "icon": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png"), "id": "hunt", "mods": {"dmg": 25.0}, "name": "狩猎", "triggers": {}},
	{"desc": "法术伤害 +25%", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbFire.png"), "id": "spark", "mods": {"spell": 0.25}, "name": "星火", "triggers": {}},
	{"desc": "生命 +180，护甲 +4", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png"), "id": "wall", "mods": {"armor": 4.0, "hp": 180.0}, "name": "坚壁", "triggers": {}},
	{"desc": "每次击杀回复 40 魔法", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/OrbWater.png"), "id": "spring", "mods": {}, "name": "泉涌", "triggers": {"on_kill_mana": 40.0}},
	{"desc": "普攻命中时减少技能冷却 1 秒", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png"), "id": "ember", "mods": {}, "name": "余烬", "triggers": {"on_hit_cdr": 1.0}},
	{"desc": "造成伤害时恢复 10% 生命", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png"), "id": "drain", "mods": {}, "name": "汲取", "triggers": {"drain": 0.1}},
	{"desc": "普攻使目标减速 40%，持续 2 秒", "icon": preload("res://Sprites/Ui/Skill Icon/Spell/BookIce.png"), "id": "frost", "mods": {}, "name": "霜痕", "triggers": {"on_hit_slow": 2.0}},
]

const RULES := {
	"clear_cd_refund": 20.0,
	"clear_levels": 3,
	"clear_recover": 0.3,
	"default_hero": "ninja_mage",
	"lab_dummy": "eye",
	"slow_ratio": 0.4,
}
