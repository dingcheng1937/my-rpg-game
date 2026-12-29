extends "res://scenes/hunt/tests/progression_test.gd"
## Two-weapon buying route with the progression pilot's combat and chest picks.
## No grants, clock skips, stat overrides or guaranteed survival.
const BUILD := [131,130] # Daedalus, then Divine Rapier
# Scout both sides of the eastern ruins before an exact map marker is known.
const SEARCH := [Vector2(3730,460), Vector2(3730,2830), Vector2(4290,2830), Vector2(4290,460)]
var seek_shop := false
var waypoint := 0
var earned := 0
var sold := 0
var spent := 0
var discounted := 0
var finished := []
var first_count := 0
var second_count := 0
var survivors := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for hero in 3:
		for map_seed in SEEDS:
			_play(hero,map_seed)
	print("Hunt growth: %d runs, %d first weapons, %d second weapons, %d alive at 9m, %d errors" % [
		3*SEEDS.size(),first_count,second_count,survivors,failures])
	quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	if ok: return
	failures += 1
	push_error(reason)


func _on_cue(kind: String, _pos: Vector2, _to: Vector2, amount: float) -> void:
	if kind=="gold": earned += roundi(amount)


func _play(hero_index: int, map_seed: int) -> void:
	boxes = 0
	drinks = 0
	earned = 0
	sold = 0
	spent = 0
	discounted = 0
	seek_shop = false
	waypoint = 0
	finished.clear()
	draft.seed = map_seed
	var run := Run.new()
	run.set_hero(hero_index)
	run.upgrade(0)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48,4)
	var initial := run.gold
	var b := Battle.new(run,map_seed)
	b.cue.connect(_on_cue)
	b.start()
	for frame in 2700: # 5 decisions/second, 9 minutes
		var previous := boxes
		_decide(b)
		if boxes!=previous or frame%5==0: _shop(b)
		b.step(0.2)
		if (frame+1)%900==0 or b.phase=="lost":
			_check(run.gold==initial+earned+sold-spent, "unexplained balance change")
			print("%s seed %d, %.1fs %s, kills %d, bosses %d, boxes %d, bounty %d, sales %d, spent %d, materials %d, balance %d, crafted %s" % [
				b.hero.name,map_seed,b.clock,b.phase,b.kills,b.boss_kills,boxes,earned,sold,spent,discounted,run.gold,finished])
		if b.phase=="lost": break
	if finished.size()>=1: first_count += 1
	if finished.size()>=2: second_count += 1
	if b.phase=="fight": survivors += 1


func _shop(b) -> void:
	var run = b.loadout
	var keep := []
	for i in range(finished.size(),BUILD.size()):
		keep.append_array(run.offer(BUILD[i],true).bag)
	# Sell only spare drops. Keep worn gear, starters and useful ingredients.
	for i in range(run.bag.size()-1,-1,-1):
		var piece: Dictionary = run.bag[i]
		if i in keep or piece.item in BUILD or not piece.has("loot_value"): continue
		var refund: int = run.resale(i)
		if refund<=0: continue
		if run.sell(i): sold += refund
		else: _check(false,"valid sale declined")
	if finished.size()==BUILD.size(): return
	var item: int = BUILD[finished.size()]
	var quote: Dictionary = run.offer(item,true)
	seek_shop = quote.price <= run.gold and not quote.restricted.is_empty()
	if seek_shop: return
	if quote.price>run.gold: return
	if not run.forge(item,true,true):
		_check(false,"affordable purchase failed")
		return
	spent += quote.price
	discounted += Items.price(item)-quote.price
	if quote.slots.is_empty():
		var dest := -1
		var best := -INF
		for slot in [0,1,3,4,5]:
			if run.gear[slot] in BUILD: continue
			var slots: Array = run.gear.duplicate()
			slots[slot] = item
			var score := _score(run.stats_for(slots))
			if score>best:
				best = score
				dest = slot
		_check(dest>=0 and run.equip(run.bag.size()-1,dest),"equip forged weapon")
	_check(item in run.gear,"weapon went missing")
	b.sync_stats()
	finished.append("%s %.1fs (-%d)" % [Items.title(item),b.clock,Items.price(item)-quote.price])


func _decide(b) -> void:
	super._decide(b)
	# The base pilot stops routing to new camps 19 s before the first hunt.
	# Resume after clearing it, preserving that preparation window each cycle.
	if b.clock<180 or b.next_boss_at-b.clock<19 or b.boss_count>0: return
	var h: Dictionary = b.hero
	if b.chasing or h.cast!="" or h.stun>0 or not _priority_target(b).is_empty(): return
	if seek_shop:
		if b.exploration.shop_found:
			if not b.moving or b.destination != b.exploration.shop: b.move_to(b.exploration.shop)
		elif not b.moving:
			if h.pos.distance_to(SEARCH[waypoint]) < 120.0: waypoint = (waypoint+1) % SEARCH.size()
			b.move_to(SEARCH[waypoint])
		return
	if b.moving: return
	if h.hp<h.max_hp*0.7 or h.mp<h.max_mp*0.5: return
	var goal := {}
	var best := INF
	for camp in b.squads:
		if camp.boss: continue
		var score: float = h.pos.distance_to(camp.pos)+maxi(0,camp.level-b.loadout.level)*800.0
		for other in b.squads:
			if other.id==camp.id: continue
			var point := Geometry2D.get_closest_point_to_segment(other.pos,h.pos,camp.pos)
			if point.distance_to(other.pos)<245: score += 950
		if score<best:
			best = score
			goal = camp
	if not goal.is_empty(): b.move_to(goal.pos)
