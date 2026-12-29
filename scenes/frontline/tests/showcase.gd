extends SceneTree
## 86-second field test. Earn a siege escort, recall, then advance with the wave.
## Capture with --fixed-fps 30 --write-movie <path>.avi --script res://scenes/frontline/tests/showcase.gd
const Front = preload("res://scenes/frontline/main.tscn")
const FPS := 30
enum Stage { LANE, SLIMES, OUTPOST, RECALL, HEAL, RALLY, ESCORT, RETREAT }
var game
var stage := Stage.LANE
var cart := {}
var escorted := false
var tower_before := 0.0
var fired_at_tower := false
var opening_kills := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	game = Front.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.muted = DisplayServer.get_name() == "headless"
	game._reset("ninja_mage")
	var b = game.sim
	for frame in range(-42,FPS*86):
		if frame == 0:
			b.start()
			b.buy(9)
			b.buy(3)
			b.learn(0)
			b.issue(Vector2(475,426))
		if frame > 0 and frame % 3 == 0:
			_play(b)
		game._process(1.0/FPS)
		if escorted and not fired_at_tower:
			for bolt in b.bolts:
				if bolt.source == cart.id and bolt.id == b.towers[1].id:
					fired_at_tower = true
					break
		if frame >= 0 and frame % (4 * FPS) == 0:
			print("stage=%s t=%.1f hero %s hp=%d mp=%d level=%d kills=%d cart=%s tower=%d" % [
				Stage.keys()[stage], b.clock, Vector2i(b.hero.pos), b.hero.hp, b.hero.mp,
				b.hero.level, b.kills, Vector2i(cart.pos) if not cart.is_empty() else "-", b.towers[1].hp])
		await process_frame
		if b.deaths > 0 or b.phase == "defeat": break
	var played: bool = fired_at_tower and b.deaths == 0 and b.towers[1].hp < tower_before
	print("Frontline escort dispatched: ",played," items ",b.inventory," last hits ",b.hero.last_hits," tower ",b.towers[1].hp)
	for voice in game.voices: voice.stop()
	game.queue_free()
	for i in 5: await process_frame
	quit(0 if played else 1)


func _play(b) -> void:
	var h: Dictionary = b.hero
	if h.points > 0:
		for group in [0,1,2]:
			if b.can_learn(h,group):
				b.learn(group)
				break
	if h.cast_slot >= 0 or h.stun > 0: return
	match stage:
		Stage.LANE:
			# Two waves of fire thin the first wave before leaving the lane.
			if b.clock > 14:
				opening_kills = b.kills
				stage = Stage.SLIMES
				b.issue(Vector2(427,173))
			elif h.pos.x > 465 and b.can_cast(h,0): b.cast(0,Vector2(711,386))
		Stage.SLIMES:
			if b.camp_timers[0] > 0 and b.kills >= opening_kills + 2:
				stage = Stage.OUTPOST
				b.issue(Vector2(741,145))
			elif h.pos.distance_to(b.CAMP_POS[0]) < 145:
				_hunt(b,"slime")
		Stage.OUTPOST:
			if b.siege_pending and b.camp_timers[1] > 0:
				stage = Stage.RECALL
				b.recall()
			elif h.pos.distance_to(b.CAMP_POS[1]) < 145:
				_hunt(b,"eye")
		Stage.RECALL:
			if b.at_base():
				stage = Stage.HEAL
				b.buy(2)
			elif b.recall_left <= 0: b.recall()
		Stage.HEAL:
			if h.hp >= h.max_hp * 0.95 and h.mp >= h.max_mp * 0.9:
				stage = Stage.RALLY
				b.issue(Vector2(389,480))
		Stage.RALLY:
			# A scheduled siege wave alone must not count as the camp reward.
			if b.siege_pending: return
			for u in b.units:
				if u.kind == "siege" and u.team == 0 and u.hp > 0 and not b.siege_wave(u.wave):
					cart = u
					tower_before = b.towers[1].hp
					stage = Stage.ESCORT
					b.issue(Vector2(1160,470),true)
					break
		Stage.ESCORT:
			if cart.hp > 0 and cart.pos.x > 500 and h.pos.distance_to(cart.pos) < 215:
				escorted = true
			if h.hp < h.max_hp * 0.38 or (escorted and b.towers[1].hp < tower_before):
				stage = Stage.RETREAT
				b.issue(b.BASE)
				return
			var target: Dictionary = b._ids.get(b.attack_target,{})
			if target.is_empty():
				if not h.moving: b.issue(Vector2(1160,470),true)
			elif not target.building and b.visible_to(0,target) and h.windup < 0:
				_attack(b,target)


func _hunt(b, kind: String) -> void:
	for u in b.units:
		if u.kind == kind and b.visible_to(0,u) and u.hp > 0:
			_attack(b,u)
			return


func _attack(b, target: Dictionary) -> void:
	var p: Vector2 = b.center(target)
	for slot in [1,0]:
		# Stun the guard first and keep the remaining spell for the last hits.
		if target.kind == "eye" and target.hp > target.max_hp * 0.5 and slot == 0: continue
		if slot == 1 and target.kind == "slime": continue
		if b.can_cast(b.hero,slot) and b.cast(slot,p): return
	if b.attack_target != target.id: b.issue(p)
