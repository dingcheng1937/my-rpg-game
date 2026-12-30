extends RefCounted
## Orders are reconsidered at human-scale intervals. Only movement, wind-up
## and the battle's shared projectile simulation run at the physics rate.
const THINK := 0.25
# Learn one rank of each basic group by level four, then specialise. The
# hunter opens with souls and learns all three directional strikes at once.
const MAGE_SKILLS := [0, 1, 0, 2, 0, 3, 0, 1, 1, 1, 3, 2, 2, 2, 3]
const HUNTER_SKILLS := [1, 0, 0, 2, 0, 3, 0, 1, 1, 1, 3, 2, 2, 2, 3]

var _think := 0.0
var _recovering := false
var _point := Vector2.ZERO
var _target := -1
var _investigate := -1
var _memory_until := 0.0
var _farm_after := 14.0
var _camp := -1
var _next_shop := 0.0


func step(b, dt: float) -> void:
	var me: Dictionary = b.rival
	_think -= dt
	var victim: Dictionary = b._ids.get(_target,{})
	if _target >= 0 and (victim.is_empty() or not b.visible_to(1,victim) or victim.hp <= 0
			or (victim.team == 1 and not b.can_deny(me,victim))):
		# Do not keep following a live position through fog or seek a new
		# target instantly when the old one vanishes.
		me.windup = -1.0
		_order(b,"观察",me.pos)
		victim = {}
	if _think <= 0:
		_think = THINK
		_develop(b,me)
		if _evade(b,me):
			me.windup = -1.0
			b._walk(me,_point,dt)
			return
		# Finish normal attacks unless a public warning calls for retreat.
		var fort: Dictionary = b.towers[0] if b.towers[0].hp > 0 else b.cores[0]
		var incoming := _under_fire(b,me,fort)
		if incoming: me.windup = -1.0
		if me.windup < 0: _decide(b,me,fort,incoming)
		if me.cast_slot >= 0:
			# The battle sim owns the cast for longer than a think interval.
			# Re-evaluate once released, before resuming an old chase order.
			_think = 0.0
			return
		victim = b._ids.get(_target,{})
	if not victim.is_empty() and victim.hp > 0:
		var inside: bool = victim.team != 2 or b._in_camp(victim,1)
		if inside and me.pos.distance_to(victim.pos) <= me.range:
			b._attack(me,victim,dt)
			return
		_point = victim.pos
	me.windup = -1.0
	if me.pos.distance_to(_point) > 2:
		b._walk(me,_point,dt)


func _order(b, state: String, point: Vector2, victim := {}) -> void:
	b.rival_state = state
	_point = point
	_target = victim.get("id",-1)
	b.rival.target = _target


func _develop(b, me: Dictionary) -> void:
	# Ranks and inventory, unlike this controller, survive a respawn.
	var plan := MAGE_SKILLS if me.hero_id == "ninja_mage" else HUNTER_SKILLS
	var spent: int = me.ranks[0] + me.ranks[1] + me.ranks[2] + me.ranks[3]
	while me.points > 0 and spent < plan.size():
		if not b.can_learn(me,plan[spent]) or not b.learn_for(me,plan[spent]): break
		spent += 1
	if b.first_wave: return
	if b.rival_inventory.has(b.Shop.BKB) and me.bkb_left <= 0.0 and b.visible_to(1,b.hero) \
			and b.hero.cast_left > 0.0 and me.pos.distance_to(b.hero.pos) < 225.0:
		b._activate_immunity(me)
	if b.clock < _next_shop or not b._in_shop(me): return
	_next_shop = b.clock + 0.20
	# Finish the opening recipe while still in base. Do not put duplicate
	# ingredients into remote storage when following the lane.
	for i in 6:
		var item: int = b.Shop.lane_purchase(me.hero_id,b.rival_inventory,b.rival_coins)
		if item < 0 or not b.buy_for(me,item): break


func _evade(b, me: Dictionary) -> bool:
	# The ring remains visible after release even if its owner disappears.
	for effect in b._effects:
		if effect.slot != 1 or effect.source.team != 0 or not b.visible_at(1,effect.pos): continue
		if _sidestep(b,me,effect.pos,effect.radius): return true
	# In opening practice only the release reveals the opponent's chosen point.
	if b.first_wave: return false
	# A dotted ground warning is public only during the visible windup.
	# An approach or turn has no warning, so never inspect its aim point.
	var foe: Dictionary = b.hero
	if not b.visible_to(1,foe) or foe.hp <= 0 or foe.cast_slot != 1 or foe.cast_left < 0: return false
	var spell: Dictionary = foe.book[1]
	if spell.target != "ground" or spell.windup - foe.cast_left < 0.1: return false
	return b.visible_at(1,foe.cast_pos) and _sidestep(b,me,foe.cast_pos,spell.radius)


func _sidestep(b, me: Dictionary, point: Vector2, radius: float) -> bool:
	var offset: Vector2 = b.center(me) - point
	if offset.length() > radius: return false
	var out := offset.normalized() if offset.length() > 3.0 else Vector2.UP
	var goal: Vector2 = me.pos - offset + out * (radius + 12)
	if not b.BOUNDS.has_point(goal):
		var side := Vector2.UP if me.pos.y > b.LANE else Vector2.DOWN
		goal = me.pos - offset + side * (radius + 12)
	_order(b,"躲避",goal)
	return true


func _mage_cast(b, me: Dictionary, victim: Dictionary, duel: bool) -> void:
	var origin: Vector2 = b.center(me)
	var aim: Vector2 = b.center(victim)
	var distance := origin.distance_to(aim)
	if duel and b.can_cast(me,3) and distance <= b.reach_for(me,3) and victim.hp <= b._power_for(me,3) * (1.0 if me.scepter else 1.0 - victim.resistance):
		if b.try_cast(me,3,aim,victim): return
	if victim.kind == "siege" or victim.get("immune",0.0) > 0.0: return
	if duel and victim.stun <= 0 and b.can_cast(me,1):
		# Lead only the movement we can see, never the player's destination.
		var landing := aim
		if victim.moving: landing += victim.dir * victim.speed * 0.42
		if origin.distance_to(landing) <= b.reach_for(me,1) and b.try_cast(me,1,landing): return
	if b.can_cast(me,0) and distance <= b.reach_for(me,0):
		b.try_cast(me,0,aim)


func _strike(b, me: Dictionary, victim: Dictionary) -> bool:
	var origin: Vector2 = b.center(me)
	var aim: Vector2 = b.center(victim)
	# The near circle can extend behind the caster. Turn normally before
	# engaging, and use only the visible motion during the strike's windup.
	if me.dir.dot(aim - origin) < 0: return false
	if victim.moving: aim += victim.dir * victim.speed * me.book[0].windup
	var slot := -1
	var miss: float = me.book[0].radius - 4.0
	for i in 3:
		if not b.can_cast(me,i): continue
		var impact: Vector2 = origin + me.dir * b.reach_for(me,i)
		var gap := impact.distance_to(aim)
		if gap < miss:
			slot = i
			miss = gap
	return slot >= 0 and b.try_cast(me,slot,aim)


func _hunter_cast(b, me: Dictionary, victim: Dictionary, duel: bool) -> void:
	if victim.kind == "siege" or victim.get("immune",0.0) > 0.0: return
	if duel and me.souls >= 6 and me.pos.distance_to(victim.pos) < 104 and b.can_cast(me,3):
		if b.try_cast(me,3,b.center(me)): return
	# Avoid exhausting a duel's two strikes for an ordinary wave or camp.
	if not duel and victim.kind != "siege" and me.mp < 3 * b.Skills.value(me,0,"cost"): return
	_strike(b,me,victim)


func _follow_up(b, me: Dictionary, victim: Dictionary) -> bool:
	if me.hero_id != "wind_hunter" or _target != victim.id: return false
	for slot in 3:
		if b.rival_cooldowns[slot] > b.Skills.value(me,slot,"cd") - THINK:
			# Do not queue a second cast blindly. Recheck the actual facing,
			# available mana and both circles after the first cast finishes.
			if _strike(b,me,victim):
				_order(b,"连击",victim.pos,victim)
				return true
			break
	return false


func _under_fire(b, me: Dictionary, fort: Dictionary) -> bool:
	# Read the path of a visible shot, not a private tower target ID.
	for bolt in b.bolts:
		if bolt.source != fort.id or not b.visible_at(1,bolt.pos): continue
		var approach: Vector2 = b.center(me) - bolt.pos
		if bolt.dir.dot(approach.normalized()) > 0.995: return true
	return false


func _fight(b, me: Dictionary, victim: Dictionary, state: String) -> void:
	_order(b,state,victim.pos,victim)
	var duel: bool = victim.kind == "hero"
	if victim.building or victim.team == me.team: return
	if victim.team == 2 and not b._in_camp(victim,1): return
	var priority: bool = duel or victim.kind in ["siege","eye","khan"]
	if priority or (me.mp > me.max_mp * 0.68 and state in ["守塔","推线"]):
		if me.hero_id == "ninja_mage": _mage_cast(b,me,victim,duel)
		else: _hunter_cast(b,me,victim,duel)


func _decide(b, me: Dictionary, fort: Dictionary, incoming: bool) -> void:
	var rival_base: Vector2 = b.cores[1].pos
	var health: float = me.hp / me.max_hp
	var seen: bool = b.visible_to(1,b.hero) and b.hero.hp > 0
	var player: Dictionary = b.hero if seen else {}
	var gap: float = me.pos.distance_to(player.pos) if seen else INF
	var guard: Dictionary = b.towers[1] if b.towers[1].hp > 0 else b.cores[1]
	var cover := false
	var front := rival_base.x
	var wave := {}
	var defend := {}
	var last := {}
	var deny := {}
	var hostile := 0
	var support := 0
	for u in b.units:
		if u.team == 2 or u.kind == "hero" or u.building or not b.visible_to(1,u) or u.hp <= 0: continue
		var d: float = me.pos.distance_to(u.pos)
		if u.team == 1:
			front = minf(front,u.pos.x)
			if u.pos.distance_to(fort.pos) < fort.range - 4 and u.hp > 30: cover = true
			if d <= 218: support += 1
			if d <= me.range and u.hp <= me.dmg and b.can_deny(me,u) and (deny.is_empty() or u.hp < deny.hp):
				deny = u
			continue
		if d < 180: hostile += 1
		if wave.is_empty() or u.pos.x > wave.pos.x: wave = u
		if d < me.range + 18 and u.hp <= me.dmg + 5 and (last.is_empty() or u.hp < last.hp): last = u
		if u.pos.distance_to(guard.pos) < 245:
			if defend.is_empty() or u.kind == "siege" or (defend.kind != "siege" and u.pos.x > defend.pos.x):
				defend = u

	if b.first_wave:
		if seen and player.pos.y < b.LANE - 72:
			_investigate = 0
			_memory_until = b.clock + 3.2
		elif seen or b.clock > _memory_until:
			_investigate = -1
	elif seen and player.pos.y < b.LANE - 72:
		_investigate = 1 if player.pos.x >= 640 else 0
		_memory_until = b.clock + 3.2
		# Re-evaluate the destination if a visible runner crosses the river.
		if _camp >= 0 and me.pos.distance_to(b.CAMP_POS[_camp]) > b.CAMP_RANGE:
			_camp = _investigate
	elif seen or b.clock > _memory_until:
		_investigate = -1

	# Use the gap between waves for a longer walk home only when there is
	# no one to contest and no allied siege to support.
	var home_time: float = me.pos.distance_to(rival_base) / me.speed
	var lull: bool = wave.is_empty() and not seen and not cover and _camp < 0 and _investigate < 0 \
			and front > fort.pos.x + fort.range + 72 and b.next_wave > home_time + 3.0
	var depleted: bool = health < 0.54 or me.mp < b.Skills.value(me,0,"cost")
	if health < 0.26 or (health < 0.39 and hostile >= support + 2) or (lull and depleted):
		_recovering = true
	if _recovering and health >= 0.88 and me.mp > me.max_mp * 0.70: _recovering = false
	if _recovering:
		_camp = -1
		_order(b,"补给" if me.pos.distance_to(rival_base) < 100 else "撤退",rival_base + Vector2(12,35))
		return

	var unsafe: bool = me.pos.distance_to(fort.pos) < fort.range + 15 and (not cover or incoming)
	if unsafe:
		# Exit on the same side of the tower. A diagonal back to the road
		# from the left camp can pass deeper through the tower's range.
		var escape_y: float = 211.0 if me.pos.y < b.LANE - 45 else b.LANE + 50.0
		_order(b,"退避",Vector2(fort.pos.x + fort.range + 62,escape_y))
		return
	var assault: bool = seen and player.pos.distance_to(guard.pos) < 210 and player.pos.y > b.LANE-95
	if not defend.is_empty() or assault:
		_camp = -1
		if not defend.is_empty() and defend.kind == "siege":
			_fight(b,me,defend,"守塔")
		elif not last.is_empty() and last.pos.distance_to(guard.pos) < 245:
			_order(b,"补刀",last.pos,last)
		elif assault and gap < 215:
			_fight(b,me,player,"守塔")
		elif not defend.is_empty():
			_fight(b,me,defend,"守塔")
		else:
			_order(b,"守塔",guard.pos + Vector2(28,40))
		return

	# Only a sighting near the entrance or an independently earned farming
	# window starts a visit. Neutral health is inspected inside the camp.
	if b.first_wave:
		if health > 0.47 and _camp < 0:
			if _investigate >= 0 or (b.clock >= _farm_after and wave.is_empty() and not seen):
				_camp = 0
		if _camp >= 0 and _visit(b,me,seen,health): return
	elif _camp < 0 and health > 0.47:
		if _investigate >= 0 and (front < 795 or me.pos.distance_to(b.CAMP_POS[_investigate]) < 320):
			_camp = _investigate
		elif b.clock >= _farm_after and front < 560 and not cover and not seen and health > 0.76:
			_camp = 1 if me.level >= 3 else 0
	if not b.first_wave and _camp == 0 and not cover and fort.kind == "tower" and me.pos.y > 268 and me.pos.x < 664:
		# Stage above the tower before cutting across to the water camp.
		_order(b,"绕行",Vector2(565,211))
		return
	if not b.first_wave and _camp >= 0 and _visit(b,me,seen,health): return

	var protected_player: bool = seen and player.pos.distance_to(fort.pos) <= fort.range + 10
	var can_trade: bool = seen and gap <= 223 and not protected_player and player.pos.y > b.LANE - 95
	if can_trade and _follow_up(b,me,player): return
	var finish: bool = can_trade and player.hp < player.max_hp * 0.38 and health > 0.43
	if finish and hostile <= support + 1:
		_fight(b,me,player,"追击")
		return
	if not last.is_empty():
		_order(b,"补刀",last.pos,last)
		return
	if not deny.is_empty():
		_order(b,"反补",deny.pos,deny)
		return
	var ranged_burst: bool = me.hero_id == "wind_hunter" and hostile == 0 and b.can_cast(me,2)
	if can_trade and (ranged_burst or gap <= me.range + 10 or (support >= hostile and front < me.pos.x - 12)):
		if me.timer > 0.3 and gap < me.range - 40:
			_order(b,"拉开",me.pos + Vector2(48,12))
		else:
			_fight(b,me,player,"消耗")
		return
	if cover and me.pos.distance_to(fort.pos) <= me.range + 30:
		_fight(b,me,fort,"拆塔" if fort.kind == "tower" else "攻核")
		return
	if not wave.is_empty() and wave.pos.x >= fort.pos.x + 68 and (cover or wave.pos.distance_to(fort.pos) > fort.range):
		if hostile > support + 1 and not seen and me.pos.distance_to(wave.pos) < 95:
			_order(b,"拉开",me.pos + Vector2(52,0))
		else:
			_fight(b,me,wave,"推线" if not seen and front < 652 else "对线")
		return
	if cover and front < fort.pos.x + fort.range:
		_fight(b,me,fort,"拆塔" if fort.kind == "tower" else "攻核")
		return
	if b.first_wave and front == rival_base.x and wave.is_empty():
		if seen and not protected_player and gap > me.range:
			_order(b,"逼近",player.pos)
		else:
			_order(b,"控线",Vector2(721,b.LANE+30))
		return
	_order(b,"跟兵",Vector2(clampf(front + 84,fort.pos.x + fort.range + 32,guard.pos.x + 20),b.LANE + 45))


func _visit(b, me: Dictionary, seen: bool, health: float) -> bool:
	var point: Vector2 = b.CAMP if b.first_wave else b.CAMP_POS[_camp]
	var present: bool = me.pos.distance_to(point) <= b.CAMP_RANGE
	if not present:
		if _investigate < 0 and seen and not b.first_wave:
			_camp = -1
			return false
		_order(b,"探营",point)
		return true
	var creep := {}
	for u in b.units:
		if u.camp == _camp and b.visible_to(1,u) and u.hp > 0 and (creep.is_empty() or u.hp < creep.hp): creep = u
	if not creep.is_empty() and creep.hp <= me.dmg:
		_order(b,"抢野",creep.pos,creep)
		return true
	if seen and b.hero.pos.distance_to(point) <= b.CAMP_RANGE and health > 0.36:
		# Both champions are ranged. Take a flank inside the leash instead
		# of planting the rival directly on top of the player and monster.
		if me.pos.distance_to(b.hero.pos) < 78:
			var flank := point + Vector2(45 if b.hero.pos.x < point.x else -45,90)
			if flank.distance_to(b.hero.pos) < 82: flank.y = point.y - 45
			_order(b,"争野",flank)
			return true
		_fight(b,me,b.hero,"争野")
		return true
	if creep.is_empty() or (health < 0.42 and creep.hp > me.dmg * 2):
		_camp = -1
		_investigate = -1
		_farm_after = INF if b.first_wave and creep.is_empty() else b.clock + 16.0
		return false
	_fight(b,me,creep,"打野")
	return true
