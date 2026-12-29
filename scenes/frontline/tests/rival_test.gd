extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/rival_test.gd

const Battle = preload("res://scenes/frontline/battle.gd")
const DT := 1.0 / 60.0

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
	await process_frame
	for test in [_duel, _counterplay, _evade, _aim, _combos, _ultimates, _development, _respawn, _last_hits,
			_camp_aggro, _siege_ownership, _live_contest, _tactical_orders, _patrol, _disengage,
			_resupply, _tower_warning, _push, _live_lane]:
		# An interrupted test must fail even if its last assertion never ran.
		_check(test.call() == true, "%s completed" % test.get_method())
	print("Frontline rival: %d checks, %d failure(s)" % [checks,failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _advance(b: Battle, seconds: float) -> void:
	for frame in ceili(seconds / DT):
		b.step(DT)


func _find(b: Battle, kind: String, team: int) -> Dictionary:
	for u in b.units:
		if u.kind == kind and u.team == team and u.hp > 0: return u
	return {}


func _count(b: Battle, kind: String, team: int) -> int:
	var count := 0
	for u in b.units:
		if u.kind == kind and u.team == team and u.hp > 0: count += 1
	return count


func _freeze_creeps(b: Battle) -> void:
	for u in b.units:
		if u.kind != "hero" and not u.building: u.stun = 10.0


func _duel() -> bool:
	for id in ["ninja_mage","wind_hunter"]:
		var b := Battle.new(id)
		b.start()
		var foe: Dictionary = b.rival
		_check(foe.team == 1 and foe.kind == "hero" and foe.hero_id != id, "Opposite hero for " + id)
		_check(not is_same(b.cooldowns,b.rival_cooldowns) and not is_same(b.inventory,b.rival_inventory),
				"Independent skill and inventory state")
		_freeze_creeps(b)
		b.hero.pos = Vector2(554,496)
		foe.pos = Vector2(618,496)
		var point := b.center(foe)
		_check(b.learn_for(b.hero,0), "Player learns first offensive skill")
		_check(b.pick(point).get("id",-1) == foe.id, "Player can pick the opposing hero")
		b.issue(point)
		_check(b.attack_target == foe.id, "Clicking an enemy hero orders an attack")
		var hp: float = foe.hp
		var player_hp: float = b.hero.hp
		foe.stun = 2.0
		b.cast(0,point)
		_advance(b,0.73)
		_check(foe.hp < hp and b.hero.hp == player_hp, "Q damages only the enemy hero")
		_check(b.cooldowns[0] > 0 and b.rival_cooldowns[0] == 0, "Player cast does not spend opponent cooldown")
		_check(not b.can_cast(foe,3) and not b.can_cast(b.hero,3), "Neither side can cast an unlearned ultimate")
	return true


func _counterplay() -> bool:
	# Isolate the delayed hit from lane damage. The warning must stay at the original position.
	for dodge in [false,true]:
		var b := Battle.new("wind_hunter")
		b.start()
		_freeze_creeps(b)
		b.hero.pos = Vector2(550,495)
		b.rival.pos = Vector2(716,495)
		b.rival_coins = 0
		b.rival.dir = Vector2.LEFT
		b.hero.timer = 2.0
		b.rival.timer = 2.0
		var soldier := _find(b,"melee",1)
		soldier.pos = b.hero.pos + Vector2(-10,-10)
		var warnings := []
		b.cue.connect(func(kind, pos, _dest, _amount):
			if kind == "enemy_seal": warnings.append(pos)
		)
		var point := b.center(b.hero)
		_check(b.learn_for(b.rival,1), "Rival learns ground spell")
		var mana: float = b.rival.mp
		b.step(DT)
		_check(b.rival.cast_slot == 1 and b.rival.mp == mana and b.rival_cooldowns[1] == 0,
				"Rival enters the normal windup before paying for a spell")
		# The windup already shows a dotted circle. Allow 100 ms to react
		# to that warning, turn 90 degrees, then walk without boots.
		_advance(b,0.10)
		_check(b.rival.cast_left > 0 and b.rival.cast_pos == point and warnings.is_empty(),
				"Rival shows a fixed warning during the unpaid windup")
		if dodge: b.issue(b.hero.pos + Vector2.UP * 128)
		for tick in 40:
			if not warnings.is_empty(): break
			b.step(DT)
		_check(warnings == [point] and b.hero.hp == b.hero.max_hp and b.rival.mp < mana,
				"Enemy seal telegraphs only after release and before impact")
		_advance(b,Battle.SEAL_DELAY + DT)
		_check(b._effects.is_empty(), "Check the outcome after the actual detonation")
		_check(soldier.hp == soldier.max_hp,"Rival seal spares its own soldier")
		_check((b.hero.hp < b.hero.max_hp) == (not dodge) and (b.hero.stun > 0) == (not dodge),
				"Player can avoid both seal damage and stun by leaving the warning")
	return true


func _evade() -> bool:
	var b := Battle.new()
	b.start()
	_freeze_creeps(b)
	b.hero.pos = Vector2(550,495)
	b.rival.pos = Vector2(690,495)
	b.hero.dir = Vector2.LEFT
	b.rival.timer = 3.0
	b.hero.timer = 3.0
	_check(b.learn_for(b.hero,1), "Player learns ground spell")
	var point := b.center(b.rival) - Vector2(36,0)
	b.cast(1,point)
	_advance(b,0.08)
	_check(b.hero.cast_left < 0 and b.rival_state != "躲避", "No evasion before the ring is visible")
	var dodged := false
	for tick in 90:
		b.step(DT)
		if b.rival_state == "躲避" and b.hero.cast_left > 0: dodged = true
	_check(dodged and b.rival.hp == b.rival.max_hp and b._effects.is_empty(),
			"Rival can react to the same visible windup warning as the player")
	return true


func _aim() -> bool:
	for slot in 3:
		var b := Battle.new()
		b.start()
		_freeze_creeps(b)
		b._rival_reward(0,b.rival_xp_needed)
		b.hero.pos = Vector2(544,500)
		b.rival.pos = b.hero.pos + Vector2(b.reach_for(b.rival,slot),0)
		b.hero.timer = 2.0
		b.step(DT)
		_check(b.rival.cast_slot == slot, "Rival chooses directional strike %d to match distance" % slot)
		_advance(b,b.rival.book[slot].windup + 2*DT)
		_check(b.rival_cooldowns[slot] > 0 and b.hero.hp < b.hero.max_hp,
				"Directional strike %d completes before any new order" % slot)
	var turn := Battle.new()
	turn.start()
	_freeze_creeps(turn)
	turn._rival_reward(0,turn.rival_xp_needed)
	turn.hero.pos = Vector2(550,500)
	turn.rival.pos = Vector2(690,500)
	turn.rival.dir = Vector2.RIGHT
	turn.step(DT)
	_check(turn.rival.cast_slot == -1 and turn.rival.dir.x > 0, "No directional strike or instant turn while facing away")
	_advance(turn,1.0 + turn.rival.book[1].windup)
	_check(turn.rival_cooldowns[1] > 0, "Rival aligns with ordinary attack turning before casting")
	return true


func _combos() -> bool:
	# Pair adjacent circles. Put a last-hit distraction in range just after
	# the first strike, then verify a follow-up only if still possible.
	for scenario in ["near_mid","mid_far","low_mana","lost_sight","sidestep"]:
		var b := Battle.new()
		b.start()
		_freeze_creeps(b)
		b._rival_reward(0,b.rival_xp_needed)
		b.rival_coins = 0
		b.hero.pos = Vector2(560,494)
		b.hero.timer = 3.0
		b.rival.pos = b.hero.pos + Vector2(170 if scenario == "mid_far" else 94,0)
		b.rival.mp = 105 if scenario == "low_mana" else 151
		var expected := 2 if scenario == "mid_far" else 0
		b.step(DT)
		var initial: int = b.rival.cast_slot
		_check(initial == 1 or initial == expected, "Hunter targets the right pair for " + scenario)
		for frame in 60:
			if b.rival.cast_slot < 0: break
			b.step(DT)
		var remaining: float = b.rival.mp
		var hp: float = b.hero.hp
		_check(remaining < 80 and hp < b.hero.max_hp, "First strike commits once for " + scenario)
		var distraction := _find(b,"ranged",0)
		distraction.pos = b.rival.pos + Vector2(-50,-120)
		distraction.hp = 10
		if scenario == "lost_sight": b.hero.pos = Vector2(80,485)
		if scenario == "sidestep": b.hero.pos += Vector2(0,-110)
		b.step(DT)
		if scenario in ["near_mid","mid_far"]:
			var next := expected if initial == 1 else 1
			_check(b.rival.cast_slot == next and b.rival_cooldowns[initial] > 0,
					"Hunter follows up using the other circle for " + scenario)
			_advance(b,b.rival.book[next].windup + 2*DT)
			_check(b.rival_cooldowns[next] > 0 and b.rival.mp >= 0 and b.rival.mp < 12 and b.hero.hp < hp,
					"Two independent casts spend 150 mana and hit for " + scenario)
		else:
			_check(b.rival.cast_slot == -1 and b.rival.mp >= remaining, "No blind follow-up for " + scenario)
	return true


func _ultimates() -> bool:
	for player in ["ninja_mage","wind_hunter"]:
		var b := Battle.new(player)
		b.start()
		_freeze_creeps(b)
		for level in range(2,7): b._rival_reward(0,b.rival_xp_needed)
		b.hero.pos = Vector2(550,495)
		b.rival.pos = Vector2(640,495)
		b.hero.timer = 3.0
		if b.rival.hero_id == "wind_hunter": b.rival.souls = 8
		else: b.hero.hp = 120
		b.step(DT)
		_check(b.rival.cast_slot == 3 and b.rival_cooldowns[3] == 0,
				"Rival starts a close-range burst or targeted finisher")
		_advance(b,b.rival.book[3].windup + 0.25)
		var hit: bool = b.hero.hp == 0 if b.rival.hero_id == "ninja_mage" else b.hero.slow > 0
		_check(b.rival_cooldowns[3] > 0 and hit, "Rival completes ultimate at level six")
	return true


func _development() -> bool:
	for player in ["ninja_mage","wind_hunter"]:
		var b := Battle.new(player)
		b.start()
		_freeze_creeps(b)
		var me: Dictionary = b.rival
		var mage: bool = me.hero_id == "ninja_mage"
		var first := 26 if mage else 25
		b.rival_coins = Battle.Shop.ITEMS[first].price
		b.step(DT)
		_check(b.rival_inventory == [first] and b.rival_stash.is_empty(), "Rival completes its first recipe before leaving base")
		_check(me.points == 0 and me.ranks[0 if mage else 1] == 1 and me.ranks[3] == 0,
				"Rival opens with the intended hero skill")
		_check(b.hero.points == 1 and b.inventory.is_empty(), "Rival development does not spend player resources")
		_advance(b,3.4)
		_check(b.rival_inventory == [first] and b.rival_coins < 10, "Rival assembles its first upgrade from components")
		for level in range(2,17):
			b._rival_reward(0,b.rival_xp_needed)
			b._brain._develop(b,me)
			var rank := 3 if level >= 16 else (2 if level >= 11 else (1 if level >= 6 else 0))
			_check(me.ranks[3] == rank, "Rival follows ultimate gates at level %d" % level)
		_check(me.ranks == [4,4,4,3], "Rival spends points across all groups")
		b._damage(b.hero,me,9999)
		_advance(b,b.rival_respawn + 0.1)
		_check(me.ranks == [4,4,4,3] and b.rival_inventory.has(first), "Respawn preserves learning and build progress")
	return true


func _respawn() -> bool:
	var b := Battle.new()
	b.start()
	b.hero.pos = Vector2(410,465)
	b.rival.pos = Vector2(532,465)
	b.recall()
	b._damage(b.hero,b.rival,20)
	_check(b.recall_left > 0, "Damage to the rival does not cancel player recall")
	b.stop()
	b._damage(b.hero,b.rival,9999)
	_check(b.rival.hp == 0 and b.rival_respawn > 0 and b.duel_kills == 1, "Rival killed and waiting to respawn")
	_check(b.respawn_left == 0 and b.deaths == 0 and b.hero.hp > 0, "Rival death leaves player alive")
	_check(b.pick(b.center(b.rival)).is_empty(), "Dead rival cannot be targeted")
	var coins: int = b.coins
	b._damage(b.hero,b.rival,9999)
	_check(b.duel_kills == 1 and b.coins == coins, "One reward per defeated hero")
	b.next_wave = 0.1
	var wave: int = b.wave
	_advance(b,b.rival_respawn + 0.1)
	_check(b.phase == "fight" and b.wave > wave, "Lane keeps running during rival respawn")
	_check(b.rival_respawn == 0 and b.rival.hp > 0 and b.rival.pos.x > b.towers[1].pos.x,
			"Rival respawns behind the enemy tower")
	_check(_count(b,"hero",1) == 1 and _count(b,"hero",0) == 1, "Exactly one living hero per side")
	b._damage(b.rival,b.hero,9999)
	_check(b.respawn_left > 0 and b.deaths == 1 and b.duel_kills == 1, "Player death is counted separately")
	_check(b.rival.hp > 0 and b.rival_respawn == 0, "Player death leaves rival active")
	var fresh := Battle.new()
	_check(fresh.duel_kills == 0 and fresh.deaths == 0 and fresh.rival_respawn == 0, "New match resets both scores")
	return true


func _last_hits() -> bool:
	for team in 2:
		var b := Battle.new()
		b.start()
		b.coins = 0
		b.rival_coins = 0
		for u in b.units:
			if u.kind in Battle.LANE_UNITS: u.pos.x = 587 if u.team == 0 else 693
		b.hero.pos = Vector2(578,470)
		b.rival.pos = Vector2(702,470)
		var attacker: Dictionary = b.hero if team == 0 else b.rival
		var victim_team: int = 1 - team
		b._damage(_find(b,"melee",team),_find(b,"melee",victim_team),9999)
		var shared: int = b.coins if team == 0 else b.rival_coins
		var shared_xp: int = b.xp if team == 0 else b.rival_xp
		_check(shared == 0 and shared_xp > 0, "Nearby team %d gets experience without last-hit gold" % team)
		b._damage(attacker,_find(b,"melee",victim_team),9999)
		var balance: int = b.coins if team == 0 else b.rival_coins
		var other_balance: int = b.rival_coins if team == 0 else b.coins
		var other_xp: int = b.rival_xp if team == 0 else b.xp
		_check(balance > 0 and attacker.last_hits == 1, "Team %d earns gold for a last hit" % team)
		_check(other_balance == 0 and other_xp == 0, "No reward for losing your own soldiers")
		_check(b.duel_kills == 0 and b.deaths == 0, "Minions never count as hero kills")
	return true


func _camp_aggro() -> bool:
	var b := Battle.new()
	b.start()
	var eye := _find(b,"eye",2)
	var home: Vector2 = eye.home
	# Neither hero should fire automatically during this isolated retaliation test.
	b.hero.timer = 10.0
	b.rival.stun = 10.0
	b.hero.pos = home + Vector2(-35,0)
	b._damage(b.hero,eye,100)
	_advance(b,0.6)
	_check(b.hero.hp < b.hero.max_hp,"The sole hero in the camp takes the first retaliation")
	b.rival.pos = home + Vector2(35,0)
	b.hero.pos = Vector2(360,Battle.LANE)
	var rival_hp: float = b.rival.hp
	var eye_hp: float = eye.hp
	_advance(b,2.0)
	_check(b.rival.hp < rival_hp and eye.hp <= eye_hp, "Guard switches to remaining rival without resetting")
	b.rival.pos = Vector2(1030,Battle.LANE)
	_advance(b,2.0)
	_check(eye.pos.is_equal_approx(home) and eye.hp > eye_hp, "Guard retreats and heals once both heroes leave")
	return true


func _siege_ownership() -> bool:
	for winner in 2:
		var b := Battle.new()
		b.start()
		var eye := _find(b,"eye",2)
		b.hero.pos = eye.pos + Vector2(-60,0)
		b.rival.pos = eye.pos + Vector2(60,0)
		var sides := [b.hero,b.rival]
		# Most damage and the finishing hit intentionally belong to different sides.
		b._damage(sides[1-winner],eye,eye.hp - 10)
		_check(eye.hp > 0 and eye.hp <= 10, "Either side can damage the guard")
		b._damage(sides[winner],eye,9999)
		_check(eye.hp == 0 and b.camp_timers[1] > 0, "One guard death starts one camp timer")
		_check(b.siege_pending == (winner == 0) and b.rival_siege_pending == (winner == 1),
				"Only the last hit wins the escort for side %d" % winner)
		b._damage(sides[1-winner],eye,9999)
		# A scheduled cart should not consume an independently earned escort.
		b.wave = 6
		b.next_wave = DT * 0.5
		b.step(DT)
		_check(b.wave == 7 and _count(b,"siege",0) == 1 and _count(b,"siege",1) == 1,
				"Both sides receive the same scheduled siege wave")
		_check(b.siege_pending == (winner == 0) and b.rival_siege_pending == (winner == 1),
				"Only the winner retains the earned escort")
		b.next_wave = DT * 0.5
		b.step(DT)
		_check(b.wave == 8 and _count(b,"siege",winner) == 2 and _count(b,"siege",1-winner) == 1,
				"One earned escort spawns on the next available wave")
		_check(not b.siege_pending and not b.rival_siege_pending, "Escort flags clear once used")
		b.next_wave = DT * 0.5
		b.step(DT)
		_check(_count(b,"siege",winner) == _count(b,"siege",1-winner) + 1,
				"An escort is never awarded twice and scheduled waves are equal")
	return true


func _live_contest() -> bool:
	var b := Battle.new()
	b.start()
	var eye := _find(b,"eye",2)
	b.hero.pos = eye.pos + Vector2(-95,0)
	b.rival.pos = eye.pos + Vector2(65,20)
	b._damage(b.hero,eye,eye.hp - 12)
	b.issue(Vector2(320,Battle.LANE))
	# From here the opponent has to choose a target, act and secure the objective on its own.
	for frame in 60 * 8:
		b.step(DT)
		if eye.hp <= 0: break
	print("Contested guard: hp %.1f, rival state %s, time %.2f" % [eye.hp,b.rival_state,b.clock])
	_check(eye.hp == 0 and b.rival_siege_pending and not b.siege_pending,
			"Rival finishes an exposed low-health guard when the player withdraws")
	return true


func _tactical_orders() -> bool:
	var b := Battle.new()
	b.start()
	_freeze_creeps(b)
	b.rival.pos = Vector2(730,419)
	var last := _find(b,"ranged",0)
	last.pos = Vector2(610,412)
	last.hp = b.rival.dmg - 1
	var friendly := _find(b,"melee",1)
	friendly.pos = Vector2(740,500)
	friendly.hp = 10
	b.step(DT)
	_check(b.rival.target == last.id, "Rival prioritizes a last hit over a simultaneous deny")
	_advance(b,2.5)
	_check(last.hp == 0 and b.rival.last_hits == 1, "Rival earns a last hit using a normal attack")
	_check(friendly.hp == 0 and b.rival.denies == 1, "Rival follows up with a legal deny")
	_check(b.rival.souls == 2, "Hunter builds a charge on each last hit and deny")
	b = Battle.new()
	b.start()
	b.rival.pos = Vector2(870,225)
	b.hero.pos = Vector2(842,194)
	var cart := b._unit("siege",0,Vector2(844,405),630,58,50,142,1.65)
	_advance(b,0.5)
	_check(b.rival.target == cart.id and b.rival.pos.y > 225, "Dangerous siege takes priority over a contested camp")
	return true


func _patrol() -> bool:
	for camp in 2:
		var b := Battle.new()
		b.start()
		b.hero.pos = Vector2(410,194) if camp == 0 else Vector2(870,225)
		if camp == 0: b.rival.pos = Vector2(539,Battle.LANE)
		b.hero.timer = 10.0
		var closest := INF
		var approached := false
		for frame in 60 * 4:
			b.step(DT)
			closest = minf(closest,b.rival.pos.distance_to(b.towers[0].pos))
			if b.rival_state == "争野":
				approached = true
				break
		_check(approached, "Reaches occupied camp %d without idling by a tower" % camp)
		_check(closest > b.towers[0].range, "Approach avoids unprotected tower fire")
	var fog := Battle.new()
	fog.start()
	fog.hero.pos = Vector2(329,160)
	_advance(fog,1.5)
	_check(fog.rival.pos.y > 360, "No instant response to an unseen water camp")
	var hidden := Battle.new()
	hidden.start()
	hidden.hero.pos = Vector2(82,475)
	hidden.hero.hp = 8
	hidden.issue(Vector2(140,476))
	_advance(hidden,1.5)
	_check(hidden.rival.pos.is_equal_approx(fog.rival.pos) and hidden.rival_state == fog.rival_state,
			"Invisible player health, position and orders do not change a decision")
	var chase := Battle.new()
	chase.start()
	chase.rival.pos = Vector2(680,450)
	chase.hero.pos = Vector2(552,450)
	chase.hero.hp = 80
	chase.step(DT)
	_check(chase.rival.target == chase.hero.id, "Rival targets a visible fleeing hero")
	chase.hero.pos = Vector2(80,490)
	chase.step(DT)
	_check(chase.rival.target == -1 and chase.rival.windup < 0, "Losing sight stops the previous attack and chase")
	return true


func _disengage() -> bool:
	var b := Battle.new("wind_hunter")
	b.start()
	b.hero.pos = Vector2(534,446)
	b.hero.hp = 76
	b.rival.pos = Vector2(690,446)
	b.rival_cooldowns[3] = 15.0
	b.step(DT)
	_check(b.rival.target == b.hero.id, "Rival pursues exposed low-health hero")
	b.hero.pos = Vector2(412,432)
	b.rival.pos = Vector2(492,448)
	_advance(b,b.rival.book[0].windup + 0.3)
	_check(b.rival.target != b.hero.id and b.rival.pos.x > 492, "Breaks pursuit under an uncovered tower")
	# A fresh lane has no player missiles already flying toward the wounded mage.
	b = Battle.new("wind_hunter")
	b.start()
	b.rival.hp = 32
	b.rival.pos = Vector2(795,460)
	_advance(b,2.9)
	_check(b.rival.pos.x > 1000, "Wounded mage withdraws")
	_advance(b,6.0)
	_check(b.rival.hp > b.rival.max_hp * 0.8 and b.rival.pos.x < 1110, "Heals at fountain and returns to lane")
	return true


func _resupply() -> bool:
	for scenario in ["wounded","dry","short_gap"]:
		var b := Battle.new()
		b.start()
		b.rival.pos = Vector2(760,450)
		b.rival.hp = b.rival.max_hp * (1.0 if scenario == "dry" else 0.46)
		if scenario == "dry": b.rival.mp = 12.0
		# Neither hero can see the other after the wave is cleared.
		for u in b.units:
			if u.kind in Battle.LANE_UNITS: u.hp = 0.0
		b.next_wave = 2.0 if scenario == "short_gap" else 16.0
		b.step(DT)
		if scenario == "short_gap":
			_check(b.rival_state != "撤退", "No unnecessary trip home when another wave is due")
			continue
		_check(b.rival_state == "撤退", "Rival uses a quiet interval to replenish " + scenario)
		_advance(b,8.0)
		_check(b.rival.hp > b.rival.max_hp*0.85 and b.rival.mp > b.rival.max_mp*0.65 and b.rival_state != "补给",
				"Rival completes resupply before the next wave for " + scenario)
	return true


func _tower_warning() -> bool:
	var b := Battle.new()
	b.start()
	_freeze_creeps(b)
	var fort: Dictionary = b.towers[0]
	b.rival.pos = fort.pos + Vector2(130,0)
	_find(b,"melee",1).pos = fort.pos + Vector2(46,0)
	fort.stun = 2.0
	fort.target = b.rival.id
	b.step(DT)
	_check(b.rival.target == fort.id, "Rival cannot see an unpublished tower attack order")
	fort.stun = 0.0
	b._attack(fort,b.rival,0.3)
	_advance(b,0.27)
	_check(b.rival_state == "退避", "Rival reacts to an incoming visible tower shot")
	return true


func _push() -> bool:
	for stage in 2:
		var b := Battle.new()
		b.start()
		_freeze_creeps(b)
		b.hero.pos = Vector2(1180,160)
		if stage == 1: b._damage(b.rival,b.towers[0],9999)
		var fort: Dictionary = b.towers[0] if stage == 0 else b.cores[0]
		b.rival.pos = fort.pos + Vector2(120,0)
		var cover := _find(b,"melee",1)
		cover.pos = fort.pos + Vector2(46,0)
		cover.hp = 500
		cover.max_hp = 500
		_advance(b,1.1)
		_check(fort.hp < fort.max_hp and b.rival.target == fort.id, "Rival attacks exposed %s behind cover" % fort.kind)
	return true


func _live_lane() -> bool:
	for id in ["ninja_mage","wind_hunter"]:
		var b := Battle.new(id)
		b.start()
		for frame in 60 * 900:
			b.step(DT)
			if b.phase != "fight": break
		var me: Dictionary = b.rival
		print("Rival %s: %s at %.1fs, level %d, CS %d/%d, build %s, player tower/core %.0f/%.0f" % [
			me.hero_id,b.phase,b.clock,me.level,me.last_hits,me.denies,b.rival_inventory,b.towers[0].hp,b.cores[0].hp])
		_check(me.last_hits > 0 and me.level > 1 and me.ranks[0] > 0, "Rival earns and spends levels in a live match")
		_check(b.phase == "defeat" and b.towers[0].hp == 0 and b.cores[0].hp == 0, "Rival pushes through an unattended lane")
	return true
