extends RefCounted
## One match. Positions refer to feet. Team 0 advances right, team 1 left, team 2 guards camps.
signal cue(kind: String, pos: Vector2, dest: Vector2, amount: float)
signal audio(kind: String)
signal message(line: String)

const Skills = preload("res://scenes/frontline/abilities.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
const Rules = preload("res://scenes/frontline/lane_rules.gd")
const Rival = preload("res://scenes/frontline/rival.gd")
const BOUNDS := Rect2(58, 139, 1164, 387)
const LANE := 405.0
const BASE := Vector2(100, LANE)
const CAMP_POS := [Vector2(410, 194), Vector2(870, 194)]
const FIELD := Rules.Data.FIELD
const TOWER := Rules.Data.TOWER
const CORE := Rules.Data.CORE
const CAMPS := Rules.Data.CAMPS
const CAMP_RANGE: float = FIELD.camp_range_px
const BASE_RANGE_SQ: float = FIELD.base_range_px * FIELD.base_range_px
const WAVE_PERIOD := Rules.WAVE_PERIOD
const RECALL_TIME: float = FIELD.recall_seconds
const SPELL_TRAVEL := Skills.WAVE_TRAVEL
const SEAL_DELAY := Skills.SEAL_DELAY
const MAX_LEVEL := Rules.MAX_LEVEL
const LANE_UNITS := ["melee", "ranged", "siege"]
const OFFSETS := {"hero":21, "melee":14, "ranged":14, "slime":14, "eye":23, "siege":23, "tower":38, "core":42, "outrunner":18, "khan":24}
const PICK_RADII := {"hero":26, "melee":19, "ranged":19, "slime":19, "eye":28, "siege":25, "tower":34, "core":48, "outrunner":22, "khan":28}
# Both champions go through the same cast, sight and economy rules.


var phase := "ready"
var first_wave := false
var hero_id: String
var hero: Dictionary
var units: Array = []
var towers: Array = []
var cores: Array = []
var bolts: Array = []
var cooldowns := [0.0, 0.0, 0.0, 0.0]
var inventory: Array = []
var coins := Rules.START_GOLD
var passive_paid := 0
var xp := 0
var xp_needed := Rules.xp_needed(1)
var kills := 0
var deaths := 0
var duel_kills := 0
var rival: Dictionary
var rival_state := "对线"
var rival_cooldowns := [0.0, 0.0, 0.0, 0.0]
var rival_inventory: Array = []
var rival_coins := Rules.START_GOLD
var rival_xp := 0
var rival_xp_needed := Rules.xp_needed(1)
var rival_respawn := 0.0
var rival_siege_pending := false
var _rival_hurt := 0.0
var _brain := Rival.new()
var clock := 0.0
var respawn_left := 0.0
var recall_left := 0.0
var wave := 1
var next_wave := WAVE_PERIOD
var camp_timers := [0.0, 0.0]
var siege_pending := false
var attack_target := -1

var _ids := {}
var _seq := 0
var _order := "hold"
var _destination := Vector2.ZERO
var _effects: Array = []
var _mage: bool
var stash: Array = []
var rival_stash: Array = []
var buyback_left := 0.0
var _first_blood := true
var _roll := RandomNumberGenerator.new()
var _hurt_left := 0.0


func _init(id := "ninja_mage", opening := false) -> void:
	first_wave = opening
	hero_id = id
	_roll.seed = 683
	_mage = hero_id == "ninja_mage"
	hero = _champion(0, hero_id, Vector2(188, 423))
	rival = _champion(1, "wind_hunter" if _mage else "ninja_mage", Vector2(1092, 423))
	for team in 2:
		cores.append(_unit("core", team, Vector2(100 if team == 0 else 1180, LANE),
				CORE.hp, CORE.damage, 0, CORE.reach_px, CORE.period))
		towers.append(_unit("tower", team, Vector2(310 if team == 0 else 970, LANE),
				TOWER.hp, TOWER.damage, 0, TOWER.reach * Skills.SCALE, TOWER.period))
		towers.back().armor = TOWER.armor
	_spawn_camp(0)
	if not first_wave: _spawn_camp(1)
	_spawn_wave(true)


func _champion(team: int, id: String, pos: Vector2) -> Dictionary:
	var u := _unit("hero", team, pos, 1.0, 0.0, 0.0, 0.0, 1.0)
	u.hero_id = id
	u.book = Skills.opening_book(id) if first_wave else Skills.make_book(id)
	u.ranks = [0,0,0,0]
	u.points = 1
	u.souls = 0
	u.stacks = 0
	u.stack_left = 0.0
	u.last_hits = 0
	u.denies = 0
	u.streak = 0
	u.immune = 0.0
	u.bkb_left = 0.0
	u.bkb_uses = 0
	u.shield_left = 0.0
	u.drum_charges = 0
	u.drum_cd = 0.0
	u.has_drum = false
	u.courier = 0
	u.delivery_left = 0.0
	u.delivery_blocked = false
	u.reliable = 0
	u.respawn_penalty = 0.0
	u.buyback_penalty = 0.0
	u.bonus_levels = 0
	u.cast_slot = -1
	u.cast_left = -1.0
	u.cast_progress = 0.0
	u.cast_target = -1
	u.cast_pos = Vector2.ZERO
	u.recovery = 0.0
	u.aggro_wait = 0.0
	u.slow = 0.0
	u.mp = 1.0
	u.max_mp = 1.0
	_stats(u, [])
	return u


func _unit(kind: String, team: int, pos: Vector2, hp: float, dmg: float, speed: float, radius: float, period: float) -> Dictionary:
	var u := {
		"drum_buff":0.0, "wave":wave, "id":_seq, "kind":kind, "team":team, "pos":pos, "home":pos, "dir":Vector2.RIGHT if team == 0 else Vector2.LEFT,
		"hp":hp, "max_hp":hp, "dmg":dmg, "speed":speed, "range":radius, "period":period, "level":1,
		"moving":false, "windup":-1.0, "flash":0.0, "stun":0.0, "armor":0.0, "timer":0.0,
		"swing_left":0.0, "swing_time":0.19, "first_wave":first_wave,
		"seen":true, "fired":0, "aggro":0.0, "building":kind == "tower" or kind == "core", "camp":-1, "target":-1, "scan":0.0, "slow":0.0,
	}
	_ids[_seq] = u
	_seq += 1
	units.append(u)
	return u


func _spawn_camp(i: int) -> void:
	var kind := "slime" if i == 0 else "eye"
	var camp: Dictionary = CAMPS[kind]
	var offsets := [Vector2(-18, -13), Vector2(18, 13)] if i == 0 else [Vector2.ZERO]
	for offset in offsets:
		var u := _unit(kind, 2, CAMP_POS[i] + offset,
				camp.hp, camp.damage, camp.speed_px, camp.reach_px, camp.period)
		u.camp = i


static func siege_wave(number: int) -> bool:
	return Rules.wave_counts(number).siege > 0


func _spawn_wave(_initial: bool) -> void:
	var count := Rules.wave_counts(wave)
	for team in 2:
		var direction := 1 if team == 0 else -1
		var x := 640 - direction * 463
		for kind in LANE_UNITS:
			var bonus: bool = kind == "siege" and count.siege == 0 and (siege_pending if team == 0 else rival_siege_pending)
			var amount: int = 1 if bonus else count[kind]
			if amount == 0: continue
			var row := Rules.creep(kind,wave)
			var behind := 0 if kind == "melee" else (48 if kind == "ranged" else 94)
			for i in amount:
				var pos := Vector2(x-direction*behind,LANE+(i-(amount-1)*0.5)*32.0)
				var troop := _unit(kind,team,pos,row.hp,row.damage,row.speed * Skills.SCALE,
						FIELD.melee_reach_px if kind == "melee" else row.reach * Skills.SCALE,row.period)
				troop.armor = row.armor
			if bonus:
				if team == 0:
					siege_pending = false
					message.emit("攻城援军已出动，跟随兵线推进！")
				else:
					rival_siege_pending = false
					message.emit("敌方哨所援军出发 · 优先摧毁攻城车")


func start() -> void:
	if phase != "ready": return
	phase = "fight"
	for u in units:
		u.seen = visible_to(0,u)
	audio.emit("start")


func skill(i: int) -> Dictionary:
	return hero.book[i]


func cost(i: int) -> int:
	return cost_for(hero,i)


func cost_for(u: Dictionary, i: int) -> int:
	if i == 3 and u.hero_id == "ninja_mage" and u.scepter:
		return Skills.SCEPTER_COST[maxi(0,u.ranks[3]-1)]
	return int(Skills.value(u,i,"cost"))


func delay(i: int) -> float:
	return Skills.value(hero,i,"cd")


func reach(i: int) -> float:
	return reach_for(hero,i)


func reach_for(u: Dictionary, i: int) -> float:
	if i == 3 and u.hero_id == "ninja_mage" and u.scepter: return Skills.SCEPTER_REACH
	return u.book[i].reach


func power(i: int) -> int:
	return _power_for(hero,i)


func _power_for(u: Dictionary, i: int) -> int:
	var value := Skills.value(u,i,"power")
	if u.book[i].target == "passive": return int(value)
	return roundi(value * u.spell)


func talent(u: Dictionary, group: int) -> Dictionary:
	return Skills.opening_talent(u,group) if first_wave else Skills.talent(u,group)


func rank(u: Dictionary, slot: int) -> int:
	return Skills.rank(u,slot)


func next_level(u: Dictionary, group: int) -> int:
	return Skills.next_level(u,group)


func can_learn(u: Dictionary, group: int) -> bool:
	var needed := next_level(u,group)
	return phase in ["ready","fight"] and u.points > 0 and needed > 0 and u.level >= needed


func learn(group: int) -> bool:
	return learn_for(hero,group)


func learn_for(u: Dictionary, group: int) -> bool:
	if not can_learn(u,group):
		if u.team == 0:
			var level := next_level(u,group)
			if not level: message.emit("该技能已学满")
			elif u.level < level: message.emit("英雄达到 %d 级可学习" % level)
			else: message.emit("没有可用技能点")
		return false
	u.ranks[group] += 1
	u.points -= 1
	_refresh_stats(u)
	if u.team == 0:
		audio.emit("bonus")
		message.emit("%s · %d 级" % [talent(u,group).name,u.ranks[group]])
	return true


func _refresh_stats(u: Dictionary) -> void:
	_stats(u,inventory if u.team == 0 else rival_inventory)


func _stats(u: Dictionary, bag: Array) -> void:
	var mage: bool = u.hero_id == "ninja_mage"
	var base: Dictionary = Skills.HEROES[u.hero_id]
	var level: int = u.level - 1
	var hp_ratio: float = u.hp / u.max_hp
	var mp_ratio: float = u.mp / u.max_mp
	# Only whole points contribute. Rebuild from the current bag after every transaction.
	var stats := {
		"str":floori(base.str + base.str_gain * level),
		"agi":floori(base.agi + base.agi_gain * level),
		"intel":floori(base.intel + base.intel_gain * level),
		"hp":base.hp, "mp":base.mp, "dmg":base.dmg, "armor":base.armor,
		"ias":base.ias, "regen":base.regen, "speed":0.0,
		"speed_pct":0.0, "hp_regen":base.hp_regen, "mana_pct":0.0,
		"magic_resist":0.0,"block":0.0,"evasion":0.0,"crit":1.0,"crit_chance":0.0,
		"spell":1.0, "leech":0.0, "spell_leech":0.0,
	}
	for i in bag:
		for key in Shop.ITEMS[i].mods:
			var amount: float = Shop.ITEMS[i].mods[key]
			match key:
				"speed","block","crit","crit_chance","evasion":
					stats[key] = maxf(stats[key],amount)
				"magic_resist":
					stats[key] = 1.0 - (1.0-stats[key]) * (1.0-amount)
				_:
					stats[key] += amount
	for key in ["str","agi","intel"]: stats[key] += 2 * u.bonus_levels
	u.scepter = Shop.has_scepter(bag)
	u.spell_shield = Shop.SPELL_SHIELD in bag
	if not u.has_drum and Shop.DRUM in bag: u.drum_charges = 6
	u.has_drum = Shop.DRUM in bag
	if u.drum_buff > 0:
		stats.ias += 10.0
		stats.speed_pct += 0.1
	u.block = stats.block
	u.evasion = stats.evasion
	u.crit = stats.crit
	u.crit_chance = stats.crit_chance
	u.resistance = 1.0 - (1.0 - base.magic_resist) * (1.0 - stats.magic_resist)
	u.strength = int(stats.str)
	u.agility = int(stats.agi)
	u.intelligence = int(stats.intel)
	u.max_hp = stats.hp + 19.0 * u.strength
	u.max_mp = stats.mp + 13.0 * u.intelligence
	u.hp = hp_ratio * u.max_hp
	u.mp = mp_ratio * u.max_mp
	u.dmg = stats.dmg + stats[base.primary] + u.souls * Skills.CHARGE_DAMAGE
	u.armor = stats.armor + u.agility / 7.0
	u.ias = stats.ias + u.agility
	u.regen = (stats.regen + 0.04 * u.intelligence) * (1.0 + stats.mana_pct)
	u.hp_regen = stats.hp_regen + 0.03 * u.strength
	u.spell = stats.spell
	u.leech = stats.leech
	u.spell_leech = stats.spell_leech
	if mage and u.stacks > 0:
		u.ias += _power_for(u,2) * u.stacks
		stats.speed_pct += Skills.BURN_SPEED[u.ranks[2]-1] * u.stacks
	var move: float = (base.speed + stats.speed) * (1.0 + stats.speed_pct)
	u.speed = clampf(move * (Skills.NOVA_MOVE_FACTOR if u.slow > 0 else 1.0),100.0,522.0) * Skills.SCALE
	u.ias = clampf(u.ias,20.0,600.0)
	u.range = base.attack_range * Skills.SCALE
	u.period = base.attack_period * 100.0 / u.ias
	u.attack_point = base.attack_point * 100.0 / u.ias

func _in_shop(u: Dictionary) -> bool:
	return phase == "ready" or u.hp <= 0 or u.pos.distance_squared_to(cores[u.team].pos) <= BASE_RANGE_SQ


func purchase_bag() -> Array:
	return inventory if _in_shop(hero) else stash


func _deliver(u: Dictionary, dt := 0.0) -> void:
	var waiting := stash if u.team == 0 else rival_stash
	if waiting.is_empty():
		u.delivery_left = 0.0
		return
	if not _in_shop(u):
		if u.courier == 0 or u.delivery_blocked: return
		if u.delivery_left <= 0.0: u.delivery_left = 12.0 if u.courier == 1 else 6.0
		u.delivery_left = maxf(0.0,u.delivery_left-dt)
		if u.delivery_left > 0.00001: return
	u.delivery_left = 0.0
	var bag := inventory if u.team == 0 else rival_inventory
	var changed := false
	var slot := 0
	while slot < waiting.size():
		if waiting[slot] == Shop.DRUM_SCROLL and Shop.DRUM in bag and u.drum_charges < 6:
			u.drum_charges = 6
			waiting.remove_at(slot)
			changed = true
			continue
		if Shop.insert(bag,waiting[slot]):
			waiting.remove_at(slot)
			changed = true
			slot = 0 # A combination might have opened up a second free slot.
		else:
			slot += 1
	if not waiting.is_empty() and not u.delivery_blocked and u.team == 0:
		message.emit("背包已满 · 剩余装备保留在储物箱")
	u.delivery_blocked = not waiting.is_empty()
	if changed:
		_refresh_stats(u)
		if u.team == 0: message.emit("装备已送入背包" if waiting.is_empty() else "已送达部分装备 · 背包已满")


func buy(index: int, variant := -1) -> bool:
	return buy_for(hero,index,variant)


func buy_for(u: Dictionary, index: int, variant := -1) -> bool:
	if phase not in ["ready","fight"]: return false
	var player: bool = u.team == 0
	var bag := inventory if player else rival_inventory
	var remote := not _in_shop(u)
	if remote: bag = stash if player else rival_stash
	var recharge := index == Shop.DRUM_SCROLL and Shop.DRUM in bag
	if recharge and (remote or u.drum_charges >= 6):
		if player: message.emit("行军鼓次数已满")
		return false
	var result := Shop.buy(bag,coins if player else rival_coins,index,variant)
	if player: message.emit(result.message + (" · 已存入储物箱" if remote and result.ok else ""))
	if not result.ok: return false
	if recharge:
		u.drum_charges = 6
		if player: message.emit("行军鼓已补满 6 次")
	if player:
		coins = result.coins
		audio.emit("coin")
	else:
		rival_coins = result.coins
	# Purchases spend unreliable gold first.
	u.reliable = mini(u.reliable,result.coins)
	u.delivery_blocked = false
	if not remote:
		_refresh_stats(u)
		_deliver(u)
	return true


func sell(slot: int) -> bool:
	if phase not in ["ready","fight"]: return false
	if not _in_shop(hero):
		message.emit("请回到泉水出售装备")
		return false
	var result := Shop.sell(inventory,coins,slot)
	message.emit(result.message)
	if not result.ok: return false
	coins = result.coins
	_refresh_stats(hero)
	_deliver(hero)
	audio.emit("coin")
	return true


func use_item(slot: int) -> bool:
	if phase != "fight" or hero.hp <= 0 or hero.stun > 0 or slot < 0 or slot >= inventory.size(): return false
	var item: int = inventory[slot]
	if item == Shop.DRUM:
		if hero.drum_charges <= 0 or hero.drum_cd > 0.0:
			message.emit("购买战鼓卷轴补充次数" if hero.drum_charges <= 0 else "行军鼓冷却中")
			return false
		hero.drum_charges -= 1
		hero.drum_cd = 30.0
		for ally in units:
			if ally.team == 0 and ally.hp > 0 and not ally.building and ally.pos.distance_to(hero.pos) <= 925*Skills.SCALE:
				ally.drum_buff = 6.0
				cue.emit("buff",center(ally),Vector2.ZERO,0.0)
		_refresh_stats(hero)
		message.emit("附近友军加速 6 秒 · 余 %d 次" % hero.drum_charges)
		return true
	if item in [Shop.COURIER,Shop.FLYING_COURIER,Shop.FLIGHT]:
		var tier := 1 if item == Shop.COURIER else 2
		if hero.courier >= tier or (item == Shop.FLIGHT and hero.courier == 0):
			message.emit("请先启用地面信使" if hero.courier == 0 else "已有同级或更快的信使")
			return false
		inventory.remove_at(slot)
		hero.courier = tier
		hero.delivery_left = 0.0
		hero.delivery_blocked = false
		_deliver(hero)
		message.emit("飞行信使已启用 · 6 秒送达" if tier == 2 else "地面信使已启用 · 12 秒送达")
		return true
	if item in Shop.TREADS:
		var next: int = Shop.TREADS[(Shop.TREADS.find(item)+1)%Shop.TREADS.size()]
		inventory[slot] = next
		_refresh_stats(hero)
		message.emit("战靴已切换 · " + Shop.ITEMS[next].name)
		return true
	if item != Shop.BKB:
		message.emit("这件装备没有已接入的主动技能")
		return false
	if hero.bkb_left > 0:
		message.emit("魔免冷却中 · %.1f 秒" % hero.bkb_left)
		return false
	_activate_immunity(hero)
	return true


func _activate_immunity(u: Dictionary) -> void:
	u.immune = maxf(5,10-u.bkb_uses)
	u.bkb_uses += 1
	u.bkb_left = 30.0 + u.immune * 5.0
	u.slow = 0.0
	if u.team == 0: recall_left = 0.0
	_refresh_stats(u)
	cue.emit("buff",center(u),Vector2.ZERO,u.immune)
	if u.team == 0: message.emit("魔法免疫 · %d 秒" % u.immune)


func buyback_price() -> int:
	return Rules.buyback_cost(hero.level,clock)


func buyback() -> bool:
	if phase != "fight" or hero.hp > 0 or respawn_left <= 0: return false
	if buyback_left > 0:
		message.emit("买活冷却剩余 %d 秒" % ceili(buyback_left))
		return false
	var price := buyback_price()
	if coins < price:
		message.emit("买活还差 %d 金币" % (price-coins))
		return false
	coins -= price
	hero.reliable = maxi(0,hero.reliable-price)
	buyback_left = Rules.BUYBACK_COOLDOWN
	hero.respawn_penalty = Rules.buyback_penalty(respawn_left)
	hero.buyback_penalty = respawn_left
	respawn_left = 0
	_revive(hero)
	message.emit("已买活 · 下次复活增加 %d 秒" % hero.respawn_penalty)
	return true


func _revive(u: Dictionary) -> void:
	var player: bool = u.team == 0
	u.pos = Vector2(78 if player else 1202, LANE + 35)
	u.hp = u.max_hp
	u.mp = u.max_mp
	u.dir = Vector2.RIGHT if player else Vector2.LEFT
	_deliver(u)
	if player: message.emit("已在基地复活")
	else: rival_state = "返线"
	cue.emit("buff",center(u),Vector2.ZERO,0.0)


func center(u: Dictionary) -> Vector2:
	return u.pos - Vector2(0, OFFSETS[u.kind])


func at_base() -> bool:
	return hero.pos.distance_squared_to(BASE) <= BASE_RANGE_SQ


func visible_at(team: int, pos: Vector2) -> bool:
	if phase != "fight": return true
	for watcher in units:
		if watcher.team != team or watcher.hp <= 0: continue
		var reach_px := 310.0 if watcher.kind == "hero" else 224.0
		if watcher.pos.distance_squared_to(pos) <= reach_px * reach_px: return true
	return false


func visible_to(team: int, u: Dictionary) -> bool:
	return u.team == team or u.building or visible_at(team,u.pos)


func can_deny(u: Dictionary, v: Dictionary) -> bool:
	if u.kind != "hero" or v.team != u.team: return false
	if v.kind == "tower": return v.hp > 0 and v.hp < v.max_hp * TOWER.deny_ratio
	return v.kind in LANE_UNITS and Rules.can_deny(v.hp,v.max_hp)


func pick(pos: Vector2, include_allies := false) -> Dictionary:
	var nearest := {}
	var distance := INF
	for u in units:
		if u.hp <= 0 or not visible_to(0,u): continue
		if u.team == 0 and not (include_allies and (u.kind in LANE_UNITS or u.kind == "tower")): continue
		# Include a building's pedestal, not just the upper silhouette.
		var d := center(u).distance_to(pos)
		if u.building: d = minf(d, u.pos.distance_to(pos))
		if d > PICK_RADII[u.kind]: continue
		# A hero remains clickable in a crowded wave.
		if u.kind == "hero": d -= 3 if first_wave else 16
		if d < distance:
			nearest = u
			distance = d
	return nearest


func _shielded(u: Dictionary) -> bool:
	return u.kind == "core" and towers[u.team].hp > 0


func _in_camp(u: Dictionary, team := 0) -> bool:
	var visitor := hero if team == 0 else rival
	return visitor.hp > 0 and visitor.pos.distance_squared_to(CAMP_POS[u.camp]) <= CAMP_RANGE * CAMP_RANGE


func _cancel_cast(u: Dictionary) -> void:
	u.cast_slot = -1
	u.cast_target = -1
	u.cast_left = -1.0
	u.cast_progress = 0.0


func stop() -> void:
	_cancel_cast(hero)
	_order = "stop"
	attack_target = -1
	recall_left = 0.0
	hero.moving = false
	hero.windup = -1.0
	if first_wave: hero.swing_left = 0.0


func recall() -> void:
	if phase != "fight" or hero.hp <= 0 or hero.stun > 0: return
	stop()
	if at_base():
		message.emit("已在己方泉水范围内")
		return
	recall_left = RECALL_TIME
	message.emit("正在回城 · 受到伤害会中断")


func issue(pos: Vector2, attack_move := false) -> void:
	if phase != "fight" or hero.hp <= 0: return
	var victim := pick(pos,attack_move)
	if not victim.is_empty():
		if victim.team == 0 and not can_deny(hero,victim):
			message.emit("己方塔生命低于 10% 时可反补" if victim.kind == "tower" else "己方小兵生命低于一半时可反补")
			return
		if _shielded(victim):
			message.emit("先摧毁敌方防御塔，解除核心护盾")
			return
		if attack_target != victim.id or hero.cast_slot >= 0: stop()
		_order = "chase"
		attack_target = victim.id
		if first_wave and victim.kind == "hero": _draw_aggro(hero)
		cue.emit("attack",victim.pos,Vector2.ZERO,0.0)
	else:
		stop()
		_order = "advance" if attack_move else "move"
		_destination = _move_goal(pos)
		cue.emit("move",_destination,Vector2.ZERO,0.0)


func _move_goal(pos: Vector2) -> Vector2:
	return pos.clamp(BOUNDS.position, BOUNDS.end)


func cast(slot: int, pos: Vector2) -> bool:
	if slot < 0 or slot >= 4: return false
	return try_cast(hero,slot,pos,pick(pos) if skill(slot).target == "enemy" else {})


func cast_error(u: Dictionary, slot: int) -> String:
	if phase != "fight" or u.hp <= 0 or slot < 0 or slot >= 4: return "当前无法施法"
	if rank(u,slot) == 0: return "尚未学习该技能"
	if u.book[slot].target == "passive": return "被动技能自动生效"
	if u.stun > 0: return "眩晕中，暂时无法施法"
	var cd: float = (cooldowns if u.team == 0 else rival_cooldowns)[slot]
	if cd > 0: return "技能冷却中 · %.1f 秒" % cd
	if u.mp < cost_for(u,slot): return "法力不足，回到己方基地补给"
	return ""


func can_cast(u: Dictionary, slot: int) -> bool:
	return u.cast_slot < 0 and cast_error(u,slot).is_empty()


func try_cast(u: Dictionary, slot: int, aim: Vector2, target: Dictionary = {}) -> bool:
	var error := cast_error(u,slot)
	if not error.is_empty():
		if u.team == 0: message.emit(error)
		return false
	var kind: String = u.book[slot].target
	if kind == "enemy":
		if target.is_empty() or target.hp <= 0 or target.team == u.team or target.building or target.kind == "siege" or not visible_to(u.team,target):
			if u.team == 0: message.emit("请选择视野内的敌方英雄、小兵或野怪")
			return false
		if target.get("immune",0.0) > 0 and not u.scepter:
			if u.team == 0: message.emit("目标魔法免疫")
			return false
		aim = center(target)
	elif kind == "facing":
		aim = center(u) + u.dir * reach_for(u,slot)
	elif kind == "self":
		aim = center(u)
	if u.team == 0:
		stop()
		_order = "hold"
	u.windup = -1.0
	u.recovery = 0.0
	u.cast_slot = slot
	u.cast_target = target.id if kind == "enemy" else -1
	u.cast_pos = aim
	u.cast_left = -1.0
	u.cast_progress = 0.0
	return true


# Negative cast_left means approaching or turning. No cost is committed until release.
func _casting(u: Dictionary, dt: float) -> bool:
	if u.cast_slot < 0: return false
	var i: int = u.cast_slot
	var s: Dictionary = u.book[i]
	var target: Dictionary = _ids.get(u.cast_target,{})
	if s.target == "enemy":
		if target.is_empty() or target.hp <= 0 or not visible_to(u.team,target) or (target.get("immune",0.0) > 0 and not u.scepter):
			_cancel_cast(u)
			if u.team == 0: message.emit("目标已丢失或魔法免疫")
			return true
		u.cast_pos = center(target)
	var from := center(u)
	var approach: bool = s.target in ["ground","enemy","direction"]
	if u.cast_left < 0:
		if approach and (from.distance_to(u.cast_pos) > reach_for(u,i) or (not target.is_empty() and target.team == 2 and not _in_camp(target,u.team))):
			_walk(u,u.cast_pos + Vector2(0,OFFSETS.hero),dt)
			return true
		if s.target in ["ground","enemy","direction"] and not _turn(u,from.direction_to(u.cast_pos),dt):
			return true
		u.cast_left = s.windup
		u.cast_upgrade = u.scepter
		if s.target == "ground" and visible_to(0,u):
			cue.emit("seal_aim" if u.team == 0 else "enemy_seal_aim",u.cast_pos,Vector2.ZERO,s.radius)
	u.cast_left = maxf(0,u.cast_left - dt)
	u.cast_progress = 1.0 - u.cast_left / s.windup
	if u.cast_left > 0.00001: return true
	if u.mp < cost_for(u,i) or (s.target == "enemy" and u.cast_upgrade != u.scepter):
		_cancel_cast(u)
		return true
	var aim: Vector2 = from + u.dir * s.reach if s.target == "facing" else u.cast_pos
	_cancel_cast(u)
	_release(u,i,aim,target)
	return true


func _release(u: Dictionary, slot: int, pos: Vector2, target: Dictionary) -> void:
	var player: bool = u.team == 0
	var s: Dictionary = u.book[slot]
	var cd := cooldowns if player else rival_cooldowns
	var from := center(u)
	var strength := _power_for(u,slot)
	u.mp -= cost_for(u,slot)
	cd[slot] = Skills.value(u,slot,"cd")
	u.fired += 1
	u.recovery = Skills.HEROES[u.hero_id].backswing
	u.swing_time = u.recovery
	u.swing_left = u.swing_time
	if u.hero_id == "ninja_mage" and u.ranks[2] > 0:
		u.stacks = mini(Skills.BURN_MAX,u.stacks+1)
		u.stack_left = Skills.BURN_TIME
		_refresh_stats(u)
	var seen := visible_to(0,u)
	if seen:
		var sounds := ["tidal_wave","light_seal","haste","thunder"] if u.hero_id == "ninja_mage" else ["wind_arrow","wind_arrow","wind_arrow","thunder"]
		audio.emit("skill/" + sounds[slot])
	match s.behavior:
		"line_sweep":
			var dest: Vector2 = from + u.dir * s.reach
			_effects.append({"source":u,"slot":0,"from":from,"dest":dest,"pos":from,"left":SPELL_TRAVEL,"hit":[],
					"power":strength,"radius":s.radius,"end_radius":Skills.WAVE_END})
			if seen or visible_at(0,dest): cue.emit("wave",from,dest,s.radius)
		"area_delayed":
			_effects.append({"source":u,"slot":1,"pos":pos,"left":SEAL_DELAY,"power":strength,
					"stun":Skills.SEAL_STUN[rank(u,slot)-1],"radius":s.radius})
			if seen or visible_at(0,pos): cue.emit("seal" if player else "enemy_seal",pos,Vector2.ZERO,s.radius)
		"target_strike":
			if target.get("spell_shield",false) and target.shield_left <= 0.0:
				target.shield_left = 17.0
				cue.emit("buff",center(target),Vector2.ZERO,0.0)
				message.emit("法术抵挡 · " + s.name)
				return
			if first_wave and u.scepter:
				if visible_to(0,target): cue.emit("strike",center(target),Vector2.ZERO,0.0)
				_damage(u,target,strength,true,true)
				return
			_effects.append({"source":u,"slot":3,"id":target.id,"left":Skills.STRIKE_DELAY,"power":strength,"pure":u.scepter})
		"gale":
			if seen or visible_at(0,pos): cue.emit("gale",pos,from,s.radius)
			for v in units:
				if _spell_target(v,u) and center(v).distance_to(pos) <= s.radius:
					_damage(u,v,strength,true)
		"nova":
			_nova(u,strength,u.souls)


func _nova(u: Dictionary, strength: int, souls: int, on_death := false) -> void:
	var origin := center(u)
	var count := blade_count(souls, on_death)
	var tier := maxi(0,rank(u,3)-1)
	# The shock debuff is independent of feather count and doesn't hit buildings.
	if visible_to(0,u): cue.emit("nova",origin,Vector2.ZERO,Skills.NOVA_DEBUFF)
	for v in units:
		if first_wave and (on_death or not visible_to(u.team,v)): continue
		if not _spell_target(v,u) or origin.distance_to(center(v)) > Skills.NOVA_DEBUFF: continue
		v.slow = Skills.NOVA_SLOW_TIME
		if v.kind == "hero": _refresh_stats(v)
	# Each blade has its own swept collision and can strike a target only once.
	for i in count:
		var dir := Vector2.from_angle(blade_angle(i,count))
		var dest: Vector2 = origin + dir * Skills.NOVA_REACH
		_effects.append({"source":u,"slot":4,"from":origin,"dest":dest,"pos":origin,
				"left":Skills.NOVA_DURATION,"hit":[],"power":strength,
				"radius":Skills.NOVA_INNER[tier] * Skills.SCALE,"end_radius":Skills.NOVA_OUTER[tier] * Skills.SCALE})
		if visible_to(0,u): cue.emit("blade",origin,dest,Skills.NOVA_DURATION)

func blade_count(souls: int, on_death := false) -> int:
	return Skills.opening_blades(souls,on_death) if first_wave else Skills.blade_count(souls,on_death)


func blade_angle(i: int, count: int) -> float:
	return deg_to_rad(floorf(360.0 / count) * (i+1)) if first_wave else TAU * i / count


func _stun(u: Dictionary, duration: float) -> void:
	u.stun = maxf(u.stun,duration)
	u.windup = -1.0
	u.swing_left = 0.0
	if u.kind == "hero":
		_cancel_cast(u)
		if u.team == 0: recall_left = 0.0
	if u.kind == "khan": u.stomp_left = -1.0


func _spell_step(dt: float) -> void:
	for j in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[j]
		var caster: Dictionary = e.source
		e.left = maxf(0.0, e.left - dt)
		if e.slot == 1:
			if e.left > 0.00001: continue
			if visible_at(0,e.pos):
				cue.emit("burst" if caster.team == 0 else "enemy_burst",e.pos,Vector2.ZERO,e.radius)
			for u in units:
				if not _spell_target(u,caster) or center(u).distance_to(e.pos) > e.radius: continue
				_stun(u,e.stun)
				_damage(caster,u,e.power,true)
		elif e.slot == 3:
			if e.left > 0.00001: continue
			var victim: Dictionary = _ids.get(e.id,{})
			if not victim.is_empty() and _spell_target(victim,caster,e.pure):
				if visible_to(0,victim): cue.emit("strike",center(victim),Vector2.ZERO,0.0)
				_damage(caster,victim,e.power,true,e.pure)
		else:
			var duration := Skills.NOVA_DURATION if e.slot == 4 else SPELL_TRAVEL
			var tip: Vector2 = e.from.lerp(e.dest, 1.0 - e.left / duration)
			for u in units:
				if not _spell_target(u,caster) or e.hit.has(u.id): continue
				var p := center(u)
				var closest := Geometry2D.get_closest_point_to_segment(p,e.pos,tip)
				var progress: float = e.from.distance_to(closest) / float(e.from.distance_to(e.dest))
				if closest.distance_squared_to(p) <= pow(lerpf(e.radius,e.end_radius,progress),2):
					e.hit.append(u.id)
					_damage(caster,u,e.power,true)
			e.pos = tip
		if e.left <= 0.00001: _effects.remove_at(j)


func _spell_target(u: Dictionary, caster: Dictionary, pure := false) -> bool:
	if u.kind == "siege" or (not pure and u.get("immune",0.0) > 0): return false
	if u.hp <= 0 or u.building or u.team == caster.team: return false
	return u.team != 2 or _in_camp(u,caster.team)


func _turn(u: Dictionary, direction: Vector2, dt: float) -> bool:
	if direction.is_zero_approx(): return true
	var remaining: float = u.dir.angle_to(direction)
	var step_angle: float = Skills.HEROES[u.hero_id].turn_rate * dt if u.kind == "hero" else 0.0
	if absf(remaining) <= step_angle or u.kind != "hero":
		u.dir = direction.normalized()
		return true
	u.dir = u.dir.rotated(clampf(remaining,-step_angle,step_angle))
	return false


func _walk(u: Dictionary, point: Vector2, dt: float) -> void:
	if u.pos.distance_squared_to(point) < 0.01: return
	if not _turn(u,u.pos.direction_to(point),dt): return
	var speed: float = u.speed * (Skills.NOVA_MOVE_FACTOR if u.kind != "hero" and u.slow > 0 else 1.0)
	if u.kind != "hero" and u.drum_buff > 0: speed *= 1.1
	u.pos = u.pos.move_toward(point, speed * dt).clamp(BOUNDS.position, BOUNDS.end)
	u.moving = true


func _hero_step(dt: float) -> void:
	if respawn_left > 0:
		respawn_left = maxf(0, respawn_left - dt)
		if respawn_left == 0: _revive(hero)
		return
	_hurt_left = maxf(0.0,_hurt_left - dt)
	if at_base() and _hurt_left == 0:
		hero.hp = minf(hero.max_hp, hero.hp + dt * hero.max_hp * FIELD.base_hp_rate)
		hero.mp = minf(hero.max_mp, hero.mp + dt * hero.max_mp * FIELD.base_mp_rate)
	hero.mp = minf(hero.max_mp, hero.mp + dt * hero.regen)
	if hero.stun > 0 or _casting(hero,dt): return
	if recall_left > 0:
		recall_left = maxf(0, recall_left - dt)
		if recall_left == 0:
			hero.pos = Vector2(78, LANE + 35)
			cue.emit("buff",center(hero),Vector2.ZERO,0.0)
		return
	if _order == "stop": return
	if _order == "hold" and hero.recovery > 0: return
	if _order == "move":
		_walk(hero,_destination,dt)
		if hero.pos.distance_to(_destination) < 1: _order = "hold"
		return
	var v: Dictionary = _ids.get(attack_target,{})
	if v.is_empty() or v.hp <= 0 or not visible_to(0,v) or (v.team == 0 and not can_deny(hero,v)):
		if _order == "chase":
			stop()
			_order = "hold"
		v = {}
	if _order != "chase":
		if v.is_empty() or hero.pos.distance_to(v.pos) > hero.range or (v.team == 2 and not _in_camp(v)):
			v = _select(hero)
			if not v.is_empty() and v.id != attack_target: hero.windup = -1.0
			attack_target = v.get("id",-1)
	if v.is_empty():
		hero.windup = -1.0
		if _order == "advance":
			_walk(hero,_destination,dt)
			if hero.pos.distance_to(_destination) < 1: stop()
	elif hero.pos.distance_to(v.pos) > hero.range or (v.team == 2 and not _in_camp(v)):
		hero.windup = -1.0
		_walk(hero,v.pos,dt)
	else:
		_attack(hero,v,dt)


func _select(u: Dictionary) -> Dictionary:
	var best := {}
	var limit: float = u.range if u.building or u.kind == "hero" else 175.0
	var score := INF
	for v in units:
		if v.hp <= 0 or u.team == v.team or _shielded(v): continue
		if v.team == 2 and not _can_acquire_neutral(u,v): continue
		if v.kind == "hero" and not u.building and u.kind != "hero" and absf(v.pos.y - LANE) > 94: continue
		var d: float = u.pos.distance_to(v.pos)
		if d > limit: continue
		# Cover from a friendly wave keeps enemy fortifications off the player.
		if u.building and v.kind == "hero": d += 500
		if d < score:
			score = d
			best = v
	return best


func _can_acquire_neutral(u: Dictionary, v: Dictionary) -> bool:
	return u.kind == "hero" and _in_camp(v,u.team)


func _unit_step(u: Dictionary, dt: float) -> void:
	if u.team == 2:
		# A camp keeps its current attacker until they leave. The other hero
		# can then inherit aggro without resetting a partially cleared camp.
		var visitor: Dictionary = _ids.get(u.target,{})
		if visitor.is_empty() or not _in_camp(u,visitor.team):
			visitor = {}
			for candidate in [hero,rival]:
				if not _in_camp(u,candidate.team): continue
				if visitor.is_empty() or u.pos.distance_to(candidate.pos) < u.pos.distance_to(visitor.pos):
					visitor = candidate
			u.target = visitor.get("id",-1)
			u.windup = -1.0
		if visitor.is_empty():
			u.windup = -1.0
			_walk(u,u.home,dt)
			u.hp = minf(u.max_hp,u.hp + u.max_hp * 0.24 * dt)
		elif u.pos.distance_to(visitor.pos) > u.range:
			u.windup = -1.0
			_walk(u,visitor.pos,dt)
		else:
			_attack(u,visitor,dt)
		return
	u.scan -= dt
	var v: Dictionary = _ids.get(u.target,{})
	# A wind-up's target may have died and been removed later in the previous tick.
	var lost_target: bool = u.target >= 0 and (v.is_empty() or v.hp <= 0)
	var provoked: bool = u.aggro > 0 and not lost_target and not v.is_empty() and u.pos.distance_to(v.pos) <= (u.range if u.building else 210.0)
	if not provoked and (lost_target or (u.scan <= 0 and u.windup < 0)):
		v = _select(u)
		u.scan = 0.12
		if u.target != v.get("id",-1): u.windup = -1.0
		u.target = v.get("id",-1)
	if v.is_empty():
		if not u.building:
			_walk(u,Vector2(1180 if u.team == 0 else 100, u.home.y),dt)
	elif u.pos.distance_to(v.pos) > u.range + _range_margin(u,v):
		u.windup = -1.0
		if not u.building: _walk(u,v.pos,dt)
	else:
		_attack(u,v,dt)


func _range_margin(u: Dictionary, v: Dictionary) -> float:
	var allowed := 5.0 if u.windup >= 0 and not u.building else 0.0
	if first_wave and v.building and u.kind == "melee":
		allowed += 28.0 if v.kind == "tower" else 36.0
	return allowed


func _separate(dt: float) -> void:
	# Keep troops visible as successive waves bunch up under a tower.
	for i in units.size():
		var u: Dictionary = units[i]
		if u.building or u.hp <= 0 or u.team == 2 or u.kind == "hero": continue
		for j in range(i+1,units.size()):
			var v: Dictionary = units[j]
			if v.team != u.team or v.hp <= 0 or v.building or absf(u.pos.x - v.pos.x) >= 32: continue
			var gap: float = u.pos.distance_to(v.pos)
			if gap >= 32: continue
			var dir: Vector2 = u.pos.direction_to(v.pos) if gap > 0 else Vector2.UP
			var force := dir * (32 - gap) * minf(0.5, 6 * dt)
			u.pos -= force
			v.pos += force


func _draw_aggro(u: Dictionary) -> void:
	if u.aggro_wait > 0: return
	u.aggro_wait = 2.5
	for defender in units:
		if defender.team == u.team or defender.team == 2 or defender.kind == "hero" or defender.hp <= 0: continue
		var limit: float = defender.range if defender.building else 160.0
		if defender.pos.distance_to(u.pos) > limit: continue
		if defender.target != u.id: defender.windup = -1.0
		defender.target = u.id
		defender.aggro = 2.0


func _attack(u: Dictionary, v: Dictionary, dt: float) -> void:
	if u.team == v.team and not can_deny(u,v):
		u.windup = -1.0
		return
	if not _turn(u,u.pos.direction_to(v.pos),dt): return
	if u.timer > 0: return
	if u.kind == "hero" and v.kind == "hero" and u.windup < 0: _draw_aggro(u)
	var windup: float = u.get("attack_point",minf(u.period * 0.3,0.26))
	u.windup = maxf(0, u.windup) + dt / windup
	if u.windup < (0.999999 if first_wave else 1.0): return
	u.windup = -1.0
	var period: float = u.period / (1.1 if u.kind != "hero" and u.drum_buff > 0 else 1.0)
	u.timer = period - windup
	if first_wave:
		# The tick on which the lockout ends is also the first wind-up tick.
		# Quantize the whole period once, so repeated 25-tick attacks stay 85
		# ticks apart at 120 IAS rather than gaining a tick on every shot.
		var release_ticks := ceili(windup/dt - 0.000001)
		u.timer = (ceili(period/dt - 0.000001) - release_ticks + 1) * dt
	u.swing_left = u.swing_time
	var amount: float = _attack_damage(u,v) * (Skills.NOVA_DAMAGE_FACTOR if u.slow > 0 else 1.0)
	if first_wave and u.kind == "hero":
		u.swing_time = Rules.Data.OPENING[u.hero_id].attack_back * 100.0/u.ias
		u.swing_left = u.swing_time
	u.fired += 1
	if u.kind == "hero" and visible_to(0,u): audio.emit("bow")
	if u.kind == "hero" and not v.building and v.team != u.team and u.crit_chance > 0 and _roll.randf() < u.crit_chance:
		amount *= u.crit
	if u.kind in ["melee","eye","outrunner","khan"]:
		_damage(u,v,amount)
	else:
		bolts.append({"pos":center(u),"dir":u.dir,"id":v.id,"source":u.id,"friendly":u.team == 0,
				"style":u.get("hero_id","") if first_wave else "",
				"speed":Skills.HEROES[u.hero_id].projectile_speed * Skills.SCALE if u.kind == "hero" else u.get("missile",342.0),"dmg":amount})


func _attack_damage(u: Dictionary, v: Dictionary) -> float:
	return u.dmg * Rules.attack_multiplier(u.kind,v.kind)


func _projectiles(dt: float) -> void:
	for i in range(bolts.size() - 1,-1,-1):
		var bolt: Dictionary = bolts[i]
		var target: Dictionary = _ids.get(bolt.id,{})
		if not target.is_empty() and target.hp > 0:
			var p := center(target)
			bolt.dir = bolt.pos.direction_to(p)
			bolt.pos = bolt.pos.move_toward(p,bolt.speed * dt)
			if bolt.pos.distance_to(p) > 0.5: continue
			# A released missile still lands if its shooter has died.
			_damage(_ids.get(bolt.source,{"kind":"fallen","team":0 if bolt.friendly else 1}),target,bolt.dmg)
		bolts.remove_at(i)


func armor_of(v: Dictionary) -> float:
	var armor: float = v.armor
	if v.building: return armor
	for owner in [hero,rival]:
		if owner.team == v.team or owner.hp <= 0 or owner.hero_id != "wind_hunter": continue
		if owner.ranks[2] > 0 and owner.pos.distance_to(v.pos) <= Skills.AURA_RANGE: armor -= Skills.AURA_REDUCTION[owner.ranks[2]-1]
	return armor


func _damage(source: Dictionary, v: Dictionary, amount: float, spell := false, pure := false) -> void:
	if phase != "fight" or v.hp <= 0 or _shielded(v): return
	var deny: bool = v.team == source.team
	if deny and (spell or not can_deny(source,v)): return
	if v.team == 2 and not first_wave and (source.kind != "hero" or not _in_camp(v,source.team)): return
	if spell:
		if v.building or v.kind == "siege": return
		if v.kind == "hero" and not pure:
			if v.immune > 0: return
			amount *= 1.0 - v.resistance
	else:
		if v.kind == "hero" and not source.get("building",false):
			if v.evasion > 0 and _roll.randf() < v.evasion: return
			amount = maxf(0.0,amount - v.block)
		var armor := armor_of(v)
		amount *= (1.0 / (1.0 + 0.06 * armor)) if armor >= 0.0 else 2.0 - pow(0.94,-armor)
	amount = minf(amount,v.hp)
	v.hp = maxf(0,v.hp - amount)
	v.flash = 1.0
	var pos := center(v)
	if visible_to(0,v): cue.emit("hit",pos,Vector2.ZERO,0.0)
	if v.kind == "hero" and v.team == 0:
		_hurt_left = 2.0
		if recall_left > 0:
			recall_left = 0.0
			message.emit("受到伤害，回城中断")
		cue.emit("hurt",pos,Vector2.ZERO,amount)
	elif v.kind == "hero":
		_rival_hurt = 2.0
	if source.kind == "hero" and not deny:
		if source.team == 0 and visible_to(0,v):
			cue.emit("magic" if spell else "damage",pos,Vector2.ZERO,amount)
		if source.hp > 0 and not v.building:
			source.hp = minf(source.max_hp,source.hp + amount * (source.spell_leech if spell else source.leech))
	if v.hp == 0: _death(v,source)


func _reward(pos: Vector2, gold: int, experience: int) -> void:
	_grant(hero,pos,gold,experience)


func _rival_reward(gold: int, experience: int) -> void:
	_grant(rival,rival.pos,gold,experience)


func _grant(u: Dictionary, pos: Vector2, gold: int, experience: int, reliable := false) -> void:
	if reliable: u.reliable += gold
	elif u.buyback_penalty > 0: gold = 0
	var player: bool = u.team == 0
	if player:
		coins += gold
		if gold > 0: cue.emit("gold",pos,Vector2.ZERO,gold)
	else:
		rival_coins += gold
	var earned := (xp if player else rival_xp) + experience
	var needed := xp_needed if player else rival_xp_needed
	while earned >= needed and u.level < MAX_LEVEL:
		earned -= needed
		u.level += 1
		needed = maxi(1,Rules.xp_needed(u.level))
		if u.level <= 16 and u.level != 15: u.points += 1
		else: u.bonus_levels += 1
		_refresh_stats(u)
		if visible_to(0,u): cue.emit("level",center(u),Vector2.ZERO,u.level)
		if player:
			audio.emit("bonus")
			message.emit("升至 %d 级" % u.level + (" · 有技能点可用" if u.points > 0 else ""))
	if u.level == MAX_LEVEL: earned = 0
	if player:
		xp = earned
		xp_needed = needed
	else:
		rival_xp = earned
		rival_xp_needed = needed


func _gain_plumes(u: Dictionary, count: int) -> void:
	if u.kind != "hero" or u.hp <= 0 or u.hero_id != "wind_hunter" or u.ranks[1] == 0: return
	u.souls = mini(Skills.CHARGE_LIMIT[u.ranks[1]-1],u.souls + count)
	_refresh_stats(u)


func _lane_reward(u: Dictionary, source: Dictionary) -> void:
	var winner := hero if u.team == 1 else rival
	var denied: bool = source.team == u.team and source.kind == "hero"
	var last: bool = source.kind == "hero" and not denied
	var nearby: bool = winner.hp > 0 and winner.pos.distance_to(u.pos) <= Rules.XP_RANGE * Skills.SCALE
	var row := Rules.creep(u.kind,u.wave)
	if last:
		source.last_hits += 1
		if source.team == 0: kills += 1
	elif denied:
		source.denies += 1
		if visible_to(0,u): cue.emit("deny",center(u),Vector2.ZERO,0.0)
	_grant(winner,center(u),_roll.randi_range(row.gold_min,row.gold_max) if last else 0,Rules.creep_xp(u.kind,denied) if nearby else 0)


func _collect(u: Dictionary, source: Dictionary) -> void:
	var previous: int = source.souls
	_gain_plumes(source,Skills.CHARGE_ON_KILL if u.kind == "hero" else Skills.CHARGE_ON_CREEP)
	if source.souls > previous and visible_to(0,u) and visible_to(0,source):
		cue.emit("plume",center(u),center(source),0.38)


func _death(u: Dictionary, source: Dictionary) -> void:
	u.moving = false
	u.windup = -1.0
	var last_hit: bool = source.kind == "hero"
	if visible_to(0,u): cue.emit("kill",center(u),Vector2.ZERO,0.0)
	if last_hit: _collect(u,source)
	match u.kind:
		"core":
			phase = "victory" if u.team == 1 else "defeat"
			audio.emit("win" if phase == "victory" else "loss")
		"tower":
			var victor := hero if u.team == 1 else rival
			var denied: bool = source.team == u.team
			var pay := Rules.TOWER_DENIED_GOLD if denied else Rules.TOWER_TEAM_GOLD
			if last_hit and not denied:
				pay += TOWER.last_hit_base
				for die in TOWER.last_hit_dice:
					pay += _roll.randi_range(1,TOWER.last_hit_sides)
			if denied and last_hit: source.denies += 1
			_grant(victor,center(u),pay,0,true)
			message.emit("敌方防御塔已摧毁 · 进攻核心！" if u.team == 1 else "我方防御塔失守 · 保护核心！")
		"hero":
			u.stun = 0.0
			u.timer = 0.0
			_cancel_cast(u)
			if u.hero_id == "wind_hunter" and u.ranks[3] > 0:
				_nova(u,_power_for(u,3),u.souls,true)
			u.souls -= floori(u.souls * Skills.CHARGE_DEATH_LOSS)
			u.stacks = 0
			u.stack_left = 0.0
			u.slow = 0.0
			u.drum_buff = 0.0
			u.aggro_wait = 0.0
			u.recovery = 0.0
			_refresh_stats(u)
			u.immune = 0.0
			var wait := Rules.respawn_time(u.level) + float(u.respawn_penalty)
			u.respawn_penalty = 0.0
			var balance := coins if u.team == 0 else rival_coins
			var loss := Rules.death_loss(u.level,balance-u.reliable)
			var winner := rival if u.team == 0 else hero
			var nearby: bool = winner.hp > 0 and winner.pos.distance_to(u.pos) <= Rules.XP_RANGE*Skills.SCALE
			var credited: bool = last_hit and source.team == winner.team
			var prize := Rules.hero_gold(u.level,_first_blood,u.streak,nearby) if credited else 0
			var first := credited and _first_blood
			if credited:
				_first_blood = false
				winner.streak += 1
			u.streak = 0
			_grant(winner,center(u),prize,Rules.hero_xp(u.level) if nearby else 0,true)
			if u.team == 0:
				stop()
				deaths += 1
				coins -= loss
				respawn_left = wait
				message.emit(("敌方首杀" if first else "英雄阵亡") + " · 损失 %d 金币 · %d 秒复活" % [loss,wait])
			else:
				rival_coins -= loss
				rival_respawn = wait
				rival_state = "阵亡"
				_brain = Rival.new()
				if attack_target == u.id: stop()
				if credited:
					kills += 1
					duel_kills += 1
					message.emit(("首杀" if first else "击败敌方英雄") + " · +%d 金币" % prize)
				else:
					message.emit("敌方英雄阵亡 · 趁机推进！")
		"outrunner","khan","eye","slime":
			_camp_reward(u,source)
		_:
			_lane_reward(u,source)


func _camp_reward(u: Dictionary, source: Dictionary) -> void:
	var elite: bool = u.kind == "eye"
	var camp: Dictionary = CAMPS[u.kind]
	if source.team == 0:
		kills += 1
		_reward(center(u),camp.gold,camp.xp)
		if elite:
			siege_pending = true
			message.emit("击败独眼卫兵 · 下一波增援攻城车")
	else:
		_rival_reward(camp.gold,camp.xp)
		if elite:
			rival_siege_pending = true
			message.emit("敌方夺下独眼哨所 · 获得攻城车")
	if not units.any(func(v): return v.camp == u.camp and v.hp > 0):
		camp_timers[u.camp] = camp.respawn_seconds


func _rival_step(dt: float) -> void:
	if rival_respawn > 0:
		rival_respawn = maxf(0,rival_respawn - dt)
		if rival_respawn == 0: _revive(rival)
		return
	_rival_hurt = maxf(0.0,_rival_hurt - dt)
	if rival.pos.distance_squared_to(cores[1].pos) <= BASE_RANGE_SQ and _rival_hurt == 0:
		rival.hp = minf(rival.max_hp,rival.hp + dt * rival.max_hp * FIELD.base_hp_rate)
		rival.mp = minf(rival.max_mp,rival.mp + dt * rival.max_mp * FIELD.base_mp_rate)
	rival.mp = minf(rival.max_mp,rival.mp + dt * rival.regen)
	if rival.stun > 0:
		rival_state = "眩晕"
		return
	if _casting(rival,dt):
		rival_state = "施法"
		return
	_brain.step(self,dt)


func _buffs(u: Dictionary, dt: float) -> void:
	u.aggro_wait = maxf(0,u.aggro_wait-dt)
	u.bkb_left = maxf(0.0,u.bkb_left-dt)
	u.shield_left = maxf(0.0,u.shield_left-dt)
	u.drum_cd = maxf(0.0,u.drum_cd-dt)
	u.immune = maxf(0.0,u.immune-dt)
	u.buyback_penalty = maxf(0.0,u.buyback_penalty-dt)
	if u.hp > 0: u.hp = minf(u.max_hp,u.hp + u.hp_regen * dt)
	_deliver(u,dt)
	u.recovery = maxf(0,u.recovery-dt)
	if u.stack_left > 0:
		u.stack_left = maxf(0,u.stack_left-dt)
		if u.stack_left == 0:
			u.stacks = 0
			_refresh_stats(u)
	if u.slow > 0:
		u.slow = maxf(0,u.slow-dt)
		if u.slow == 0: _refresh_stats(u)


func _world_step(dt: float) -> void:
	next_wave -= dt
	while next_wave <= 0.000001:
		wave += 1
		next_wave += WAVE_PERIOD
		_spawn_wave(false)
	for i in 2:
		if camp_timers[i] > 0:
			camp_timers[i] = maxf(0,camp_timers[i] - dt)
			if camp_timers[i] == 0: _spawn_camp(i)


func step(dt: float) -> void:
	if phase != "fight": return
	var income := Rules.passive_gold(clock+dt) - Rules.passive_gold(clock)
	clock += dt
	buyback_left = maxf(0.0,buyback_left-dt)
	if hero.buyback_penalty <= 0:
		coins += income
		passive_paid += income
	if rival.buyback_penalty <= 0: rival_coins += income
	_world_step(dt)
	for i in 4:
		cooldowns[i] = maxf(0, cooldowns[i] - dt)
		rival_cooldowns[i] = maxf(0, rival_cooldowns[i] - dt)
	_buffs(hero,dt)
	_buffs(rival,dt)
	for u in units:
		u.moving = false
		if u.drum_buff > 0:
			u.drum_buff = maxf(0,u.drum_buff-dt)
			if u.kind == "hero" and u.drum_buff == 0: _refresh_stats(u)
		u.timer = maxf(0, u.timer - dt)
		u.swing_left = maxf(0.0,u.swing_left - dt)
		u.aggro = maxf(0, u.aggro - dt)
		u.flash = maxf(0, u.flash - 6 * dt)
		u.stun = maxf(0, u.stun - dt)
		if u.kind != "hero": u.slow = maxf(0,u.slow-dt)
	# In the opening, a newly released projectile begins travelling on the next tick.
	if first_wave:
		_spell_step(dt)
		_projectiles(dt)
	_hero_step(dt)
	_rival_step(dt)
	if not first_wave:
		_spell_step(dt)
		_projectiles(dt)
	for u in units:
		if phase != "fight": return
		if u.kind != "hero" and u.hp > 0 and u.stun <= 0:
			_unit_step(u,dt)
	_separate(dt)
	for j in range(units.size()-1,0,-1):
		var u: Dictionary = units[j]
		if u.hp <= 0 and not u.building and u.kind != "hero":
			_ids.erase(u.id)
			units.remove_at(j)
	for u in units:
		u.seen = visible_to(0,u)
