extends RefCounted

const Core = preload("res://combat/core.gd")
## One instance per hunt. Slots contain persistent item instances; statuses
## and summoned companions live on this battle clock only.
const SCALE := preload("res://scenes/frontline/abilities.gd").SCALE
const ACTIVE := {
	# Target, mana, cooldown, range (map units), description.
	35:["self",0,80,0,"魔免 10 至 5 秒，随使用次数递减"],
	66:["self",0,0,0,"原地潜伏，移动或攻击时现身"],
	69:["self",0,30,0,"虚无 4 秒，免物理伤害，不能普攻，承受魔法伤害提高 40%"],
	70:["self",0,17,0,"附近敌人施法时储能，上限 10 次。每层回复 15 生命和魔法"],
	72:["self",0,0,0,"切换到力量形态"],
	73:["self",0,0,0,"切换到智力形态"],
	74:["self",0,0,0,"切换到敏捷形态"],
	75:["point",75,50,0,"引导 3 秒后传送到指定位置。移动、施法或受伤会中断，与回城卷轴共享冷却"],
	77:["self",0,8,0,"相位移动 4 秒，移速提高 16%"],
	78:["self",35,55,0,"回复 135 魔法"],
	83:["self",10,25,0,"护甲提高 2，持续 25 秒"],
	85:["self",0,0,0,"开关共享光环，开启时协战投影伤害提高 10%"],
	86:["enemy",0,100,600,"点金普通随从，获得 190 金和 2.5 倍经验"],
	95:["self",25,17,0,"反弹 100% 实际承伤，持续 4.5 秒"],
	98:["enemy",0,8,600,"普攻追加 25 物伤，施法延后 0.625 秒。主动打断并渐缓减速 4 秒，共 8 次"],
	99:["enemy",0,8,600,"普攻追加 25 物伤，施法延后 0.625 秒。升级重获 8 次打断和 4 秒减速"],
	101:["enemy",75,60,700,"支配普通随从，化为跟随作战的投影，持续 60 秒"],
	102:["self",25,25,0,"狂热 12 秒，攻速加 100、移速加 30%，受到的伤害提高 30%"],
	104:["enemy",75,23,700,"吹起敌人或自己 2.5 秒，期间无敌且无法行动。敌人落地受 50 魔法伤害"],
	107:["self",225,45,0,"恢复 250 生命，护甲提高 2，持续 25 秒"],
	115:["self",165,50,0,"解晕并召出 2 个幻象，持续 20 秒。近战伤害 33%，冷却 35 秒，远程伤害 28%"],
	117:["self",75,28,0,"隐身并加速 20%，持续 14 秒。破隐一击额外造成 175 伤害"],
	118:["enemy",180,35,600,"造成 400 魔法伤害"],
	119:["enemy",180,30,650,"造成 500 魔法伤害"],
	120:["enemy",180,25,700,"造成 600 魔法伤害"],
	121:["enemy",180,20,750,"造成 700 魔法伤害"],
	122:["enemy",180,15,800,"造成 800 魔法伤害"],
	124:["self",50,95,0,"召出战士和射手投影，攻击 35 和 31，协战 40 秒"],
	125:["self",50,95,0,"召出战士和射手投影，攻击 49 和 43，协战 40 秒"],
	126:["self",50,95,0,"召出战士和射手投影，攻击 63 和 55，协战 40 秒"],
	134:["self",0,0,0,"开关灼烧光环，每秒对 700 范围内敌人造成 50 魔法伤害"],
	138:["self",0,35,0,"额外获得 175% 普攻吸血，持续 3.5 秒"],
	141:["self",0,35,0,"牺牲蝴蝶的闪避，提升 20% 移速，持续 8 秒"],
	142:["enemy",0,7,1000,"自己和目标的护甲均降低 7，持续 7 秒"],
	144:["self",375,195,0,"刷新技能及其他已装备物品的冷却，不影响刷新球"],
	146:["enemy",100,30,800,"妖术打断目标，使其无法行动 3.5 秒"],
	150:["self",50,35,0,"普攻 25% 触发 150 点连锁闪电。静电盾持续 15 秒，受击 20% 反击 200 点"],
	156:["self",0,300,0,"击杀队长储能，每层每秒回蓝 1。消耗 1/3 充能，回复 500 加每层 30 生命"],
	158:["self",0,70,0,"坚守 10 秒，每次格挡 50，护甲加 2"],
	161:["self",0,0,0,"开关邪恶之力，力量加 25、攻击加 31、攻速加 10，每秒损失 40 生命"],
	163:["self",100,30,0,"周围敌人攻速降低 40%。冰爆造成 200 魔法伤害并减速 40%，持续 4 秒"],
	165:["enemy",100,18,900,"沉默 5 秒，结束时追加期间所受伤害的 30%"],
	167:["self",0,17,0,"附近敌人施法时储能，上限 17 次。每层回复 15 生命和魔法"],
	169:["point",25,20,800,"按面向推动自己或敌人 600 距离。点地则将自己向该处推动"],
	171:["self",100,60,0,"吸收魔抗减免前的 400 点魔法伤害，持续 12 秒"],
	174:["enemy",0,7,950,"击杀队长储能。8 秒造成 150 纯粹伤害或自疗 400，受击停疗"],
	176:["self",0,30,0,"牺牲 150 生命，获得 150 临时魔法，10 秒后回收未用部分"],
	178:["enemy",150,30,800,"对敌虚无 3 秒，减速 80%，造成 75 加两倍主属性的魔法伤害。对己虚无 4 秒"],
	179:["self",0,30,0,"鼓舞 6 秒，攻速加 10、移速加 10%，共 6 次"],
	181:["point",75,30,1000,"区域内敌人受到的魔法伤害增加 25%，持续 25 秒"],
	183:["enemy",50,10,1200,"目标减速 60%，持续 4 秒"],
	184:["enemy",100,30,600,"普攻 15% 降低敌人移速和攻速 20%，持续 4 秒。缴械近战 3 秒、远程 4.5 秒"],
	185:["enemy",150,60,140,"近战 25%、远程 10% 重击眩晕 1.4 秒。主动击晕 2 秒"],
	186:["self",0,0,0,"开关共享光环，开启时协战投影伤害提高 10%"],
}
const PASSIVE := {
	30:"强化大招",64:"普攻有 20% 概率额外造成 40 伤害",
	67:"毒伤每秒 3 点，近战减速 12%、远程 4%，持续 4 秒",79:"攻击或受伤后，额外回复及 25 点移速失效 13 秒",
	91:"普攻 15% 降低敌人移速和攻速 20%，持续 4 秒",93:"近战 25%、远程 10% 重击眩晕 1.4 秒，间隔 2 秒",
	96:"普攻有 25% 概率触发 120 点连锁闪电",109:"普攻 16% 降低敌人移速和攻速 32%，持续 5 秒",
	110:"普攻使目标护甲降低 7，持续 15 秒",112:"近战普攻溅射 35% 伤害",
	128:"每 17 秒抵挡一次敌方指定目标的法术",133:"普攻必中，35% 概率额外造成 100 伤害并打断",
	136:"近战 4 秒、远程 6 秒未受击后，每秒回复 2% 最大生命",140:"降低目标 35% 移速和 45% 攻速，近战 5 秒、远程 3 秒",
	152:"提升自身及召唤物 15% 基础攻击",154:"降低附近敌人 5 护甲并提高协战投影 20% 攻速",
}
var summons: Array[Dictionary] = []
var _buffs := {}
var _affected := {}
var _serial := 0
var _barrier := 0.0
var _mana_credit := 0.0
var _next_bash := 0.0
var _next_burn := 0.0
var _next_static := 0.0
var _last_damage := -100.0
var _last_attack := -100.0
var _armlet := false
var _sharing := false
var _radiance := false
var _family_cd := {}
var _travel_origin := Vector2.ZERO
var _travel_target := Vector2.ZERO
var _manta_until := 0.0
var _urn_left := 0.0


func spent_mana(amount: float) -> void:
	_mana_credit = maxf(0,_mana_credit-amount)


func travel_cd(b) -> float:
	return maxf(0.0,_family_cd.get(75,0.0)-b.clock)


func remaining(b,id: int) -> float:
	return maxf(0.0,_family_cd.get(_family(id),0.0)-b.clock)


func share_cooldown(b,id: int,duration: float) -> void:
	if duration<=0: return
	var family := _family(id)
	_family_cd[family] = b.clock+duration
	for other: Dictionary in b.loadout._worn:
		if _family(other.get("item",-1))==family: other.cd = maxf(other.cd,duration)


static func _family(id: int) -> int:
	if id in [69,178]: return 69
	if id in [70,167]: return 70
	if id in [98,99]: return 98
	if id >= 118 and id <= 122: return 118
	if id in [124,125,126]: return 124
	return id


static func target(id: int) -> String:
	return ACTIVE[id][0] if id in ACTIVE else "none"


static func can_self_cast(id: int) -> bool:
	return id in [104,169,174,178]


static func aimed_at_self(id: int, origin: Vector2, point: Vector2) -> bool:
	return can_self_cast(id) and point.distance_to(origin-Vector2(0,24))<=33


static func cost(id: int) -> float:
	return ACTIVE[id][1] if id in ACTIVE else 0.0


static func cooldown(id: int) -> float:
	return ACTIVE[id][2] if id in ACTIVE else 0.0


static func reach(id: int) -> float:
	return ACTIVE[id][3] * SCALE if id in ACTIVE else 0.0


static func initial_charges(id: int) -> int:
	if id in [98,99,156]: return 8
	return 6 if id == 179 else 0


static func desc(id: int) -> String:
	return ACTIVE[id][4] if id in ACTIVE else PASSIVE.get(id,"")


func status(b) -> String:
	var labels := PackedStringArray()
	if b.hero.get("item_hidden",false): labels.append("隐身")
	if b.hero.get("item_teleport",0.0)>b.clock:
		labels.append("传送 %.1f" % (b.hero.item_teleport-b.clock))
	if _urn_left>0: labels.append("灵龛 %.1f" % _urn_left)
	if _armlet: labels.append("邪恶之力")
	if _barrier > 0: labels.append("屏障 %d" % ceili(_barrier))
	if not summons.is_empty(): labels.append("协战 ×%d" % summons.size())
	var names := {69:"虚无",77:"相位",83:"护甲",95:"反伤",102:"狂热",104:"吹风",107:"恢复",
		138:"吸血",141:"振翅",142:"破甲",150:"静电盾",158:"坚守",176:"临时魔法"}
	for id in _buffs:
		if id in names: labels.append("%s %d" % [names[id],ceili(_buffs[id]-b.clock)])
	return "  ".join(labels)


func blocks_spell(b) -> bool:
	for piece: Dictionary in b.loadout._worn:
		if piece.get("item",-1) == 128 and piece.cd <= 0.0:
			piece.cd = 17.0
			return true
	return false


func on_threat(b,u: Dictionary) -> void:
	if b.hero.pos.distance_to(u.pos) > 1200*SCALE: return
	for piece: Dictionary in b.loadout._worn:
		if piece.get("item",-1) in [70,167]:
			piece.charges = mini(10 if piece.item == 70 else 17,piece.charges+1)


func on_kill(b,u: Dictionary) -> void:
	if not u.captain: return
	var urn_ready: bool = b.hero.pos.distance_to(u.pos) <= 1425*SCALE
	for piece: Dictionary in b.loadout._worn:
		if piece.get("item",-1) == 174 and urn_ready:
			piece.charges += 2 if piece.charges == 0 else 1
			urn_ready = false
		elif piece.get("item",-1) == 156:
			piece.charges += 1


func _refresh(b) -> void:
	var l = b.loadout
	var h: Dictionary = b.hero
	h.item_hidden = 66 in _buffs or 117 in _buffs
	h.item_disarm = 69 in _buffs or h.get("item_teleport",0.0)>b.clock
	h.item_cyclone = 104 in _buffs
	var old_armlet := _armlet
	_armlet = false
	_sharing = false
	_radiance = false
	for piece: Dictionary in l._worn:
		match piece.get("item",-1):
			85,186: _sharing = _sharing or piece.get("toggle",true)
			134: _radiance = _radiance or piece.get("toggle",true)
			161: _armlet = _armlet or piece.get("toggle",false)
	var mods := modifiers_at(b.clock,_armlet)
	if mods == l.boost: return
	var hp: float = h.hp
	var mp: float = h.mp
	l.boost = mods
	l._rebuild()
	b.sync_stats()
	if hp > 0 and old_armlet != _armlet:
		h.hp = clampf(hp+(475 if _armlet else -475),1,h.max_hp)
	h.mp = minf(mp,h.max_mp)


# The inventory can evaluate a proposed toggle without changing the wearer.
func modifiers_at(clock: float, armlet: bool) -> Dictionary:
	var mods := {}
	if armlet: mods = {"str":25,"dmg":31,"ias":10}
	if 77 in _buffs: mods.speed_pct = 0.16
	if 117 in _buffs: mods.speed_pct = mods.get("speed_pct",0.0)+0.2
	if 102 in _buffs:
		mods.speed_pct = mods.get("speed_pct",0.0)+0.30
		mods.ias = mods.get("ias",0)+100
	if 141 in _buffs:
		mods.speed_pct = mods.get("speed_pct",0.0)+0.20
		mods.flutter = true
	if clock < maxf(_last_damage,_last_attack)+13: mods.broken_boots = true
	if 176 in _buffs: mods.mp = 150
	if 83 in _buffs or 107 in _buffs: mods.armor = 2
	if 158 in _buffs: mods.armor = mods.get("armor",0)+2
	if 142 in _buffs: mods.armor = mods.get("armor",0)-7
	return mods


func tick(b,dt: float) -> void:
	var h: Dictionary = b.hero
	if h.get("item_teleport",0.0)>0:
		if b.moving or b.chasing or h.stun>0 or h.cast!="" or h.pos!=_travel_origin:
			h.item_teleport = 0.0
			b.notice.emit("传送已中断")
		elif h.item_teleport <= b.clock+0.0001:
			h.item_teleport = 0.0
			h.pos = b._outside(_travel_target,h.pos)
			b.destination = h.pos
			b.cue.emit("move",h.pos,h.pos,0.0)
	if _urn_left>0:
		Core.restore(h, 50.0*minf(dt,_urn_left))
		_urn_left = maxf(0.0,_urn_left-dt)
	for id in _buffs.keys():
		if _buffs[id] > b.clock and not (id == 66 and (b.moving or h.moving or 66 not in b.loadout.gear)): continue
		_buffs.erase(id)
		if id == 171: _barrier = 0
		if id == 176:
			h.mp = maxf(0,h.mp-_mana_credit)
			_mana_credit = 0
	_refresh(b)
	if _armlet: h.hp = maxf(1.0,h.hp-40*dt)
	if 136 in b.loadout.gear and b.clock-_last_damage >= (4.0 if b.loadout.melee else 6.0):
		Core.restore(h, h.max_hp*0.02*dt)
	for piece: Dictionary in b.loadout._worn:
		if piece.is_empty(): continue
		piece.cd = maxf(piece.cd,_family_cd.get(_family(piece.item),0.0)-b.clock)
		if piece.get("item",-1) == 156: Core.restore(h, piece.charges*dt, true)
	if _radiance and b.clock >= _next_burn:
		_next_burn = b.clock+1.0
		for u: Dictionary in _near(b,h.pos,700*SCALE): b.deal(u,50.0)
	_tick_debuffs(b)
	_tick_summons(b,dt)


func _heal(b,amount: float) -> void:
	var h: Dictionary = b.hero
	var restored := minf(amount,h.max_hp-h.hp)
	if restored <= 0: return
	Core.restore(h, restored)
	b.cue.emit("heal",h.pos,h.pos,restored)


func _near(b,center: Vector2,radius: float) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for u: Dictionary in b.enemies:
		if u.hp > 0 and not u.get("item_invulnerable",false) and center.distance_squared_to(u.pos) <= radius*radius:
			units.append(u)
	return units


func _invalid(b,piece: Dictionary,point: Vector2,u: Dictionary,check_distance := true) -> String:
	var id: int = piece.get("item",-1)
	if id not in ACTIVE: return "该物品没有主动技能"
	if b.phase != "fight" or b.hero.hp <= 0: return "战斗中才能使用物品"
	if b.hero.stun > 0 and id != 115: return "眩晕中，无法使用物品"
	if b.hero.get("item_cyclone",false): return "吹风期间无法使用物品"
	var remaining := maxf(piece.cd,_family_cd.get(_family(id),0.0)-b.clock)
	if remaining > 0.0001: return "物品冷却还剩 %.1f 秒" % remaining
	if b.hero.mp < cost(id): return "魔法不足"
	if id in [70,98,99,156,167,174,179] and piece.charges <= 0: return "没有可用充能"
	if id == 35 and b.loadout.immune > 0: return "魔免仍在生效"
	if (id == 69 or (id == 178 and u.get("id",-1)==b.hero.id)) and b.loadout.immune>0: return "魔免期间无法虚无"
	if id == 179 and b.loadout.drum_buff > 0: return "战鼓仍在生效"
	if id in [107,158,171] and id in _buffs: return "相同效果仍在生效"
	if id == 176 and b.hero.hp <= 150: return "生命不足，无法献祭"
	if id == 176 and id in _buffs: return "已有临时魔法"
	if id == 75 and (b.supplies.channel > 0 or b.hero.get("item_teleport",0)>0): return "正在传送中"
	if id == 75 and b.supplies.tp_ready>b.clock: return "回城卷轴共享冷却中"
	if target(id) == "point" and not point.is_finite(): return "请选择施放地点"
	if target(id) == "enemy" or (id == 169 and not u.is_empty()):
		if u.is_empty() or u.hp <= 0 or u.get("item_invulnerable",false): return "请选择可攻击的敌人"
		if id in [86,101] and (u.captain or u.boss): return "只能对普通小队的随从使用"
		point = u.pos
	if check_distance and reach(id) > 0 and b.hero.pos.distance_to(point) > reach(id): return "超出物品施放距离"
	return ""


func use(b,slot: int,point: Vector2,enemy_id: int) -> bool:
	var l = b.loadout
	if slot < 0 or slot >= l.gear.size(): return false
	var piece: Dictionary = l._worn[slot]
	var u: Dictionary = b.enemy(enemy_id)
	if can_self_cast(l.gear[slot]) and enemy_id <= 0 and point.is_finite():
		if aimed_at_self(l.gear[slot],b.hero.pos,point):
			u = b.hero
		elif l.gear[slot]==169:
			u = b.enemy(b.pick(point))
	var error := _invalid(b,piece,point,u)
	if not error.is_empty():
		l.message = error
		b.notice.emit(error)
		return false
	var id: int = piece.item
	var h: Dictionary = b.hero
	var mana := cost(id)
	Core.spend(h, mana)
	spent_mana(mana)
	piece.cd = cooldown(id)
	if id != 66:
		_buffs.erase(66)
	if id != 117:
		_buffs.erase(117)
	if id == 169:
		var unit: Dictionary = h if u.is_empty() else u
		var direction: Vector2 = h.pos.direction_to(point) if u.is_empty() else unit.dir
		if unit.id == h.id: b.stop()
		else: b._engage(b._by_squad[unit.squad_id])
		unit.pos = b._outside(unit.pos+direction*600*SCALE,unit.pos)
		if unit.id == h.id: b.destination = unit.pos
		b.cue.emit("move",unit.pos,unit.pos,0.0)
	elif target(id) == "enemy" and u.get("id",-1)==h.id:
		match id:
			104:
				b.stop()
				h.stun = 2.5
				_buffs[104] = b.clock+2.5
			174:
				piece.charges -= 1
				_urn_left = 8.0
			178: _buffs[69] = b.clock+4
	elif target(id) == "enemy":
		_cast_enemy(b,u,piece)
	else:
		_cast_self(b,slot,piece,point)
	share_cooldown(b,id,piece.cd)
	_refresh(b)
	b.sync_stats()
	l.message = desc(id)
	b.cue.emit("buff",h.pos,h.pos,0.0)
	return true


func _cast_self(b,slot: int,piece: Dictionary,point: Vector2) -> void:
	var id: int = piece.item
	var h: Dictionary = b.hero
	var l = b.loadout
	var durations := {69:4,77:4,83:25,95:4.5,102:12,107:25,117:14,138:3.5,141:8,150:15,158:10,171:12,176:10}
	if id in durations: _buffs[id] = b.clock+durations[id]
	match id:
		35:
			_buffs.erase(69)
			l.immune = maxf(5,10-l._bkb_uses)
			l._bkb_uses += 1
			piece.cd = 30.0+l.immune*5
		66:
			if 66 in _buffs: _buffs.erase(66)
			else:
				b.stop()
				_buffs[66] = INF
		70,167:
			_heal(b,15*piece.charges)
			Core.restore(h, 15*piece.charges, true)
			piece.charges = 0
		72,73,74:
			piece.item = 72+(id-71)%3
			l.gear[slot] = piece.item
			l._rebuild()
		75:
			b.stop()
			h.item_teleport = b.clock+3.0
			_travel_origin = h.pos
			_travel_target = point
		78: Core.restore(h, 135, true)
		85,134,186: piece.toggle = not piece.get("toggle",true)
		107: _heal(b,250)
		115:
			h.stun = 0.0
			_manta_until = b.clock+0.1
			piece.cd = 35.0 if l.melee else 50.0
			_retire(["illusion"])
			for i in 2: _summon(b,"illusion",l.stats.dmg*(0.33 if l.melee else 0.28),20)
		124,125,126:
			_retire(["melee","archer"])
			_summon(b,"melee",35+(id-124)*14,40)
			_summon(b,"archer",31+(id-124)*12,40)
		144:
			b.spells.refresh(b)
			for other: Dictionary in l._worn:
				if not other.is_empty() and other.item != 144:
					other.cd = 0.0
					_family_cd.erase(_family(other.item))
		156:
			_heal(b,500+30*piece.charges)
			piece.charges -= ceili(piece.charges/3.0)
		161:
			piece.toggle = not piece.get("toggle",false)
			for other: Dictionary in l._worn:
				if other.get("item",-1)==161 and other.uid!=piece.uid: other.toggle=false
		163:
			b.cue.emit("w",h.pos,h.pos,900*SCALE)
			for u in _near(b,h.pos,900*SCALE):
				_tag(b,u,"frost",4.0)
				b.deal(u,200)
		171: _barrier = 400.0
		176:
			b.combat_core.damage(h, 150.0)
			_refresh(b)
			_mana_credit = 150
			h.mp += 150
		179:
			piece.charges -= 1
			l.drum_buff = 6.0
			l._rebuild()
		181:
			b.cue.emit("w",point,point,600*SCALE)
			for u in _near(b,point,600*SCALE): _tag(b,u,"veil",25)


func _cast_enemy(b,u: Dictionary,piece: Dictionary) -> void:
	var id: int = piece.item
	var l = b.loadout
	b._engage(b._by_squad[u.squad_id])
	match id:
		86,101:
			if id == 86: u.midas = true
			else:
				u.dominated = true
				_retire(["tamed"])
				_summon(b,"tamed",u.dmg,60.0)
			b.deal(u,u.hp+1,"pure")
		98,99:
			piece.charges -= 1
			b.stun_enemy(u,0.1)
			_tag(b,u,"purge",4)
		104:
			b.stun_enemy(u,2.5)
			_tag(b,u,"cyclone",2.5)
		118,119,120,121,122:
			b.cue.emit("r",b.hero.pos,u.pos,0.0)
			b.deal(u,400+(id-118)*100)
		142:
			_buffs[id] = b.clock+7
			_tag(b,u,"medallion",7)
		146: b.stun_enemy(u,3.5)
		165:
			b.stun_enemy(u,0.01)
			u.orchid_damage = 0.0
			_tag(b,u,"orchid",5)
		174:
			piece.charges -= 1
			u.urn_next = b.clock+1.0
			_tag(b,u,"urn",8)
		178:
			_tag(b,u,"ethereal",3)
			b.deal(u,75+2*(l.stats.agility if l.base.primary=="agi" else (l.stats.strength if l.melee else l.stats.intelligence)))
		183: _tag(b,u,"atos",4)
		184: _tag(b,u,"halberd",3.0 if u.melee else 4.5)
		185: b.stun_enemy(u,2.0)


func _tag(b,u: Dictionary,key: String,duration: float) -> void:
	if u.hp <= 0: return
	if not u.has("afflictions"): u.afflictions = {}
	# Teammates may affect the same enemy. Only the most recent applier
	# resolves each timed hit and its kill credit.
	if not u.has("appliers"): u.appliers = {}
	u.appliers[key] = b.hero.id
	if key == "poison": u.poison_speed = 0.88 if b.loadout.melee else 0.96
	u.afflictions[key] = b.clock+duration
	_affected[u.id] = u
	_rates(b,u)


func _rates(b,u: Dictionary) -> void:
	var a: Dictionary = u.afflictions
	u.item_speed = 1.0
	u.item_attack_speed = 1.0
	u.item_silence = maxf(0,a.get("orchid",0.0)-b.clock)
	u.item_disarm = maxf(0,maxf(a.get("halberd",0.0),a.get("ethereal",0.0))-b.clock)
	u.item_invulnerable = a.has("cyclone")
	if "poison" in a: u.item_speed = u.poison_speed
	if "dust" in a: u.item_speed = minf(0.85,u.item_speed)
	if "chill" in a: u.item_attack_speed -= 0.4
	if "maim" in a:
		u.item_speed = minf(0.8,u.item_speed)
		u.item_attack_speed -= 0.2
	if "great_maim" in a:
		u.item_speed = minf(0.68,u.item_speed)
		u.item_attack_speed -= 0.32
	if "skadi" in a:
		u.item_speed = minf(0.65,u.item_speed)
		u.item_attack_speed -= 0.45
	if "frost" in a: u.item_speed = minf(0.6,u.item_speed)
	if "atos" in a: u.item_speed = minf(0.4,u.item_speed)
	if "ethereal" in a: u.item_speed = minf(0.2,u.item_speed)
	if "purge" in a: u.item_speed = minf(u.item_speed,maxf(0.1,1.0-(a.purge-b.clock)/4.0))
	u.item_attack_speed = maxf(0.2,u.item_attack_speed)


func _tick_debuffs(b) -> void:
	if b.hero.hp>0 and 163 in b.loadout.gear:
		for u in _near(b,b.hero.pos,900*SCALE): _tag(b,u,"chill",0.2)
	for key in _affected.keys():
		var u: Dictionary = _affected[key]
		if u.hp <= 0:
			_affected.erase(key)
			continue
		var a: Dictionary = u.afflictions
		for effect in ["urn","poison"]:
			if effect not in a or u.appliers[effect] != b.hero.id: continue
			var next: String = effect+"_next"
			if u[next] <= b.clock+0.0001 and u[next] <= a[effect]+0.0001:
				u[next] += 1.0
				b.deal(u,18.75 if effect=="urn" else 3.0,"pure" if effect=="urn" else "magic")
		for effect in a.keys():
			if a[effect] > b.clock+0.0001 or u.appliers[effect] != b.hero.id: continue
			a.erase(effect)
			u.appliers.erase(effect)
			if effect == "cyclone":
				u.item_invulnerable = false
				b.deal(u,50)
			if effect == "orchid": b.deal(u,u.orchid_damage*0.3)
		_rates(b,u)
		if a.is_empty(): _affected.erase(key)


func _retire(kinds: Array) -> void:
	for i in range(summons.size()-1,-1,-1):
		if summons[i].kind in kinds: summons.remove_at(i)


func _summon(b,kind: String,power: float,duration: float) -> void:
	_serial += 1
	var side := Vector2.from_angle(_serial*2.4)
	summons.append({"id":-_serial,"kind":kind,"pos":b._outside(b.hero.pos+side*40,b.hero.pos),
		"dir":side,"until":b.clock+duration,"power":power,"moving":false,"swing":0.0,"timer":0.0})


func _tick_summons(b,dt: float) -> void:
	if summons.is_empty(): return
	var h: Vector2 = b.hero.pos
	var nearby := _near(b,h,305)
	for i in range(summons.size()-1,-1,-1):
		var s := summons[i]
		if s.until <= b.clock:
			summons.remove_at(i)
			continue
		s.swing = maxf(0,s.swing-dt)
		s.timer -= dt*(1.2 if 154 in b.loadout.gear else 1.0)
		var prey := {}
		var best := INF
		if not b.hero.item_hidden:
			for u in nearby:
				if u.hp<=0: continue
				var d: float = s.pos.distance_to(u.pos)
				if u.id == b.target_id: d = 0.0
				if d >= best: continue
				prey = u
				best = d
		var reach_px := 162 if s.kind == "archer" or (s.kind == "illusion" and not b.loadout.melee) else 58
		var goal := h+Vector2.from_angle(i*2.4)*56
		if not prey.is_empty(): goal = prey.pos
		if s.pos.distance_to(h)>670.0: s.pos = b._outside(h+Vector2.from_angle(i*2.4)*56,h)
		s.moving = false
		if s.pos.distance_to(goal) > (8 if prey.is_empty() else reach_px) or b.is_blocked(s.pos,goal):
			b._walk(s,goal,135,dt)
		elif not prey.is_empty() and s.timer<=0:
			s.dir = s.pos.direction_to(goal)
			s.swing = 0.2
			s.timer = 1.15
			var factor := 1.0
			if _sharing: factor += 0.1
			if 152 in b.loadout.gear: factor += 0.15
			if b.loadout.drum_buff > 0: factor += 0.1
			b.deal(prey,s.power*factor,"physical")
			b.cue.emit("swing",s.pos,goal,28.0)


func on_swing(b) -> float:
	_last_attack = b.clock
	var backstab := 175.0 if 117 in _buffs else 0.0
	_buffs.erase(66)
	_buffs.erase(117)
	b.hero.item_hidden = false
	return backstab


func on_cast(b,slot := -1) -> void:
	_buffs.erase(66)
	_buffs.erase(117)
	b.hero.item_hidden = false
	if slot >= 0: spent_mana(b.cost(slot))


func before_attack(b,u: Dictionary,amount: float) -> float:
	var gear: Array = b.loadout.gear
	if 110 in gear: _tag(b,u,"desolator",15.0)
	if 64 in gear and b._rng.randf()<0.20: amount += 40.0
	return amount


func on_attack(b,u: Dictionary,actual: float) -> void:
	var gear: Array = b.loadout.gear
	var melee: bool = b.loadout.melee
	if 138 in _buffs: _heal(b,actual*1.75)
	if melee and 112 in gear:
		for other in _near(b,u.pos,250*SCALE):
			if other.id != u.id: b.deal(other,actual*0.35,"pure")
	if (96 in gear or 150 in gear) and b._rng.randf()<0.25:
		_chain(b,u,150.0 if 150 in gear else 120.0,12 if 150 in gear else 4)
	if u.hp <= 0: return
	if 67 in gear:
		if not u.get("afflictions",{}).has("poison"): u.poison_next = b.clock+1.0
		_tag(b,u,"poison",4.0)
	if 140 in gear: _tag(b,u,"skadi",5.0 if melee else 3.0)
	if 109 in gear and b._rng.randf()<0.16: _tag(b,u,"great_maim",5.0)
	elif (91 in gear or 184 in gear) and b._rng.randf()<0.15: _tag(b,u,"maim",4.0)
	if (93 in gear or 185 in gear) and b.clock>=_next_bash and b._rng.randf()<(0.25 if melee else 0.1):
		_next_bash = b.clock+2.0
		b.stun_enemy(u,1.4)
	if 133 in gear and b._rng.randf()<0.35:
		b.stun_enemy(u,0.01)
		b.deal(u,100.0)
	if u.hp > 0 and (98 in gear or 99 in gear):
		# Ordinary patrols use timers, heroes and neutral casters have actual mana.
		var burn := 25.0
		if u.has("mp"):
			burn = minf(burn,u.mp)
			Core.spend(u, burn)
		else:
			u.next_cast = maxf(b.clock,u.next_cast)+burn*0.025
		b.deal(u,burn,"physical")


func _chain(b,first: Dictionary,power: float,count: int) -> void:
	var visited := {}
	var victim := first
	for i in count:
		visited[victim.id] = true
		if victim.hp>0:
			b.cue.emit("r",b.hero.pos,victim.pos,0.0)
			b.deal(victim,power)
		var best := 900*SCALE
		var next := {}
		for candidate: Dictionary in b.enemies:
			if candidate.hp<=0 or candidate.id in visited or candidate.get("item_invulnerable",false): continue
			var d: float = victim.pos.distance_to(candidate.pos)
			if d > best: continue
			best = d
			next = candidate
		if next.is_empty(): break
		victim = next


func modify_hit(b,u: Dictionary,amount: float,damage_type: String) -> float:
	var effects: Dictionary = u.get("afflictions",{})
	if damage_type == "magic":
		if "ethereal" in effects: amount *= 1.4
		if "veil" in effects: amount *= 1.25
	elif damage_type == "physical":
		if "ethereal" in effects: return 0.0
		var armor: float = u.armor - u.get("aura_loss",0)
		if "desolator" in effects: armor -= 7
		if "medallion" in effects: armor -= 7
		if 154 in b.loadout.gear and b.hero.pos.distance_to(u.pos)<=900*SCALE: armor -= 5
		# Battle resolves base armor immediately after this hook. Compensate
		# once, without mutating shared monster stats or allowing negative HP.
		if armor != u.armor or armor < 0.0:
			amount *= Core.armor_divisor(u.armor)
			amount *= Core.armor_multiplier(armor)
	if "orchid" in effects:
		# Count hits after mitigation. A healer can restore the victim's HP
		# during silence without cancelling the damage already accumulated.
		var actual: float = amount / Core.armor_divisor(u.armor) if damage_type=="physical" else amount
		u.orchid_damage += clampf(actual,0,u.hp)
	return amount


func block_profile(l,source: Dictionary) -> Vector2:
	if 158 in _buffs: return Vector2(50,1)
	if l.stats.block<=0: return Vector2.ZERO
	if 147 in l.gear or 158 in l.gear: return Vector2(l.stats.block,0.8)
	var captain: bool = 173 in l.gear and source.get("captain",false)
	return Vector2(l.stats.block,1.0 if captain else 0.6)


func physical_multiplier(b) -> float:
	if 69 in _buffs or 104 in _buffs or b.clock<_manta_until: return 0.0
	var armor: float = b.loadout.stats.armor
	var multiplier := Core.armor_multiplier(armor)
	return multiplier * (1.3 if 102 in _buffs else 1.0)


func on_hurt(b,source: Dictionary,amount: float,spell: bool,_normal := false) -> float:
	if b.clock<_manta_until or 104 in _buffs: return 0
	if 69 in _buffs:
		if not spell: return 0.0
		amount *= 1.4
	if spell and 102 in _buffs: amount *= 1.3
	if spell and _barrier > 0:
		var ratio := maxf(0.001,1.0-b.loadout.stats.resistance)
		var absorbed := minf(_barrier,amount/ratio)
		_barrier -= absorbed
		amount = maxf(0.0,amount-absorbed*ratio)
	# Absorbed hits must not interrupt channels, reflect or reset resting.
	amount = b.spells.absorb(b,amount)
	if amount<=0: return 0.0
	_urn_left = 0.0
	b.hero.item_teleport = 0.0
	_last_damage = b.clock
	if not source.is_empty() and source.hp > 0:
		if 95 in _buffs: b.deal(source,amount,"pure")
		if 150 in _buffs and b.clock >= _next_static and b._rng.randf()<0.2:
			_next_static = b.clock+1.0
			_chain(b,source,200.0,5)
	return amount
