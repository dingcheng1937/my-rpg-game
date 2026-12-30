extends "res://scenes/hunt/tests/draft_progression_test.gd"
## Follow the real free-build route through two hunts. No grants after the
## opening loadout, skipped time, invisible targets or guaranteed victories.
const CRYSTALYS := 113
const DAEDALUS := 131
var earned := 0
var sold := 0
var spent := 0
var weapon_at := -1.0
var rerolled := -1


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	var completed := 0
	for hero in 3:
		var before := completed
		for map_seed in SEEDS:
			if _run(hero,map_seed): completed += 1
		_check(completed>before,"no complete build route for hero %d" % hero)
	print("Hunt build route: %d runs, %d equipped builds, %d reached 360s, %d cleared both hunts, %d errors" % [
		3*SEEDS.size(),completed,arrived,victories,failures])
	quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	if ok: return
	failures += 1
	push_error(reason)


func _on_cue(kind: String, _from: Vector2, _to: Vector2, amount: float) -> void:
	if kind=="gold": earned += roundi(amount)


func _run(hero_index: int, map_seed: int) -> bool:
	boxes = 0
	drinks = 0
	picks = 0
	waypoint = 0
	earned = 0
	sold = 0
	weapon_at = -1.0
	rerolled = -1
	draft.seed = map_seed
	var run := Run.new()
	run.start_build(hero_index,map_seed)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	var initial := run.gold
	var b := Battle.new(run,map_seed)
	b.cue.connect(_on_cue)
	spent = run.offer(79,true).price
	_check(run.forge(79,true,true),"opening Tranquil Boots")
	b.sync_stats()
	b.start()
	var first_clear := -1.0
	for frame in 60*450:
		if frame%12==0:
			var previous := boxes
			_decide(b)
			if boxes!=previous or frame%60==0: _shop(b)
		b.step(b.DT)
		if b.phase!="fight": break
		while not run.pending_levels.is_empty():
			if not _pick(b):
				_check(false,"invalid draft in build route")
				return false
		if b.boss_count==0 and b.boss_kills>0:
			if first_clear<0: first_clear = b.clock
			if b.boss_kills==2: break
	if b.clock+b.EPS>=360: arrived += 1
	var won := b.phase=="fight" and b.boss_count==0 and b.boss_kills==2
	if won: victories += 1
	_check(run.gold==initial+earned+sold-spent,"gold ledger after real combat and purchases")
	_check(picks==run.level-1 and run.pending_levels.is_empty(),"one decision for every level")
	_check(picks==0 or (run.rerolls_left==0 and rerolled in run.slots),"one equipped redraw")
	print("%s seed %d: %s %.1fs, first clear %.1fs, Lv.%d, redraw %s, slots %s, boxes %d, sales %d, spent %d, gold %d, Daedalus %.1fs" % [
		b.hero.name,map_seed,"cleared" if won else ("lost" if b.phase=="lost" else "timeout"),b.clock,first_clear,
		run.level,Book.ALL[rerolled].name if rerolled>=0 else "none",run.slots,boxes,sold,spent,run.gold,weapon_at])
	return rerolled>=0 and sold>0 and weapon_at>=0


func _pick(b) -> bool:
	if picks>0: return super._pick(b)
	var run = b.loadout
	var hand: Array = run.draft_skills().duplicate()
	if not run.reroll_skill(0): return false
	rerolled = run.choices[0]
	if rerolled in hand or not run.choose_skill(0): return false
	var slot := 4 if Book.ALL[rerolled].target=="passive" else 1
	if not run.assign_skill(rerolled,slot,false): return false
	picks += 1
	b.skill_changed()
	return true


func _shop(b) -> void:
	var run = b.loadout
	var keep: Array = run.offer(DAEDALUS,true).bag if weapon_at<0 else []
	# Never sell opening items, equipped upgrades or a reserved component.
	for i in range(run.bag.size()-1,-1,-1):
		var part: Dictionary = run.bag[i]
		if i in keep or not part.has("loot_value") or part.item in [CRYSTALYS,DAEDALUS]: continue
		var refund := floori(Items.price(part.item)*0.5)
		if refund<=0: continue
		if run.sell(i): sold += refund
		else: _check(false,"valid spare drop sale")
	if weapon_at>=0: return
	var have_sword: bool = CRYSTALYS in run.gear or run.bag.any(func(p): return p.item==CRYSTALYS)
	var item := DAEDALUS if have_sword else CRYSTALYS
	var order: Dictionary = run.offer(item,true)
	if run.gold<order.price: return
	if not order.restricted.is_empty() or not run.forge(item,true,true):
		_check(false,"cannot complete the field recipe")
		return
	spent += order.price
	if order.slots.is_empty():
		_check(run.equip(run.bag.size()-1,0),"wear purchased weapon")
	_check(item in run.gear,"crafted result is equipped")
	b.sync_stats()
	if item==DAEDALUS:
		_check(order.price<=Items.price(item)-Items.price(CRYSTALYS),"credit the intermediate sword")
		weapon_at = b.clock


func _decide(b) -> void:
	super._decide(b)
	# The inherited pilot waits for the first hunt after 161 s. Seek visible
	# camps again once the squad is cleared, until the next 19 s preparation.
	if b.clock<180 or b.boss_count>0 or b.next_boss_at-b.clock<=19: return
	var h: Dictionary = b.hero
	if b.moving or b.chasing or h.stun>0 or h.cast!="" or not _priority_target(b).is_empty(): return
	if h.hp<h.max_hp*0.75 or h.mp<h.max_mp*0.45: return
	if h.pos.distance_to(TRAIL[waypoint])<110: waypoint = (waypoint+1)%TRAIL.size()
	var target: Vector2 = TRAIL[waypoint]
	var best := INF
	for camp in b.squads:
		if not b.visible_at(camp.pos) or camp.level>b.loadout.level+1: continue
		var distance: float = h.pos.distance_to(camp.pos)
		if distance<best:
			best = distance
			target = camp.pos
	b.move_to(target)
