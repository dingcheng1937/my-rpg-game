extends SceneTree
## Exercise the actual run model and modal input routing without spending
## real minutes grinding to 25. Cast and hit tests live in skill_runtime_test.
const Main = preload("res://scenes/hunt/main.tscn")
const Run = preload("res://scenes/hunt/loadout.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
var failures := 0
var checks := 0
var game


func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for role in 3:
		for run_seed in 12: _draft_run(role,run_seed)
	_controls()
	game.queue_free()
	await process_frame
	print("Hunt draft: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _draft_run(role: int, run_seed: int) -> void:
	var l := Run.new()
	l.start_build(role,run_seed)
	_check(l.known.size()==1 and l.slots[0]==role*4 and not l.upgrade(0),"one removable starting skill")
	_check(l.gain_xp(l.Lane.EXPERIENCE.total_xp.back()) == 24,"24 queued decisions")
	for level in range(2,26):
		var hand := l.draft_skills().duplicate()
		_check(l.pending_levels[0]==level and hand.size()==3 and l.draft_skills()==hand,"stable three-card hand")
		var upgrade := false
		var new_pick := -1
		for id: int in hand:
			var gate := l.next_requirement(id)
			_check(hand.count(id)==1 and gate>0 and gate<=level,"unique valid offers")
			if not l.known.has(id): new_pick = hand.find(id)
			else:
				_check(id in l.slots,"upgrade from equipped skills")
				upgrade = true
		var eligible := false
		for equipped: int in l.slots:
			if equipped<0: continue
			var gate := l.next_requirement(equipped)
			if gate>0 and gate<=level: eligible = true
		_check(eligible==upgrade and new_pick>=0,"both categories guaranteed when available")
		var idx := new_pick if run_seed%2==0 else level%3
		var pick: int = hand[idx]
		var previous: int = l.known.get(pick,0)
		_check(l.choose_skill(idx) and not l.choose_skill(idx) and l.known[pick]==previous+1,"one pick per level")
		if previous!=0: continue
		_check(l.draft_skills().is_empty() and l.fresh_skill==pick,"resolve replacement before next level")
		var slot := 4+level%2 if Book.ALL[pick].target=="passive" else level%4
		_check(not l.assign_skill(pick,0 if slot>=4 else 4,false),"slot restrictions")
		_check(l.assign_skill(pick,slot,false) and l.slots[slot]==pick,"immediate swap")
		_check(not l.assign_skill(-1,slot,false),"no second combat swap")
	_check(l.choices.is_empty() and l.pending_levels.is_empty() and l.gain_xp(900)==0,"no extra choice at cap")
	if run_seed%2==0: _check(l.known.size()==25,"enough distinct skills even with no upgrades")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	game._input(event)


func _controls() -> void:
	game = Main.instantiate()
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(19)
	_key(KEY_H)
	_key(KEY_H)
	_key(KEY_SPACE)
	var b = game.battle
	var l = game.loadout
	b._hurt(12,"训练",false)
	l.gain_xp(500)
	b.chests.append({"id":900,"pos":b.hero.pos,"level":1,"tier":0})
	game._toward_chest = 900
	game._process(0)
	var frozen: float = b.clock
	_key(KEY_ESCAPE)
	_key(KEY_C)
	for i in 70: game._process(0.1)
	_check(game.screen=="draft" and b.clock==frozen and not game.gear.visible,"no skip, time or shop while choosing")
	var id: int = l.choices[0]
	_key(KEY_1)
	_check(game.screen=="equip_pick","offer immediate equip")
	var passive: bool = Book.ALL[id].target=="passive"
	_key(KEY_W if passive else KEY_2)
	_check(game.screen=="equip_pick","cannot put a skill in a wrong socket")
	_key(KEY_1 if passive else KEY_E)
	_check(l.slots[4 if passive else 2]==id and game.screen=="draft","combat swap and second level")
	for i in 3:
		if l.known.has(l.choices[i]): continue
		_key(KEY_1+i)
		_key(KEY_ESCAPE)
		break
	_check(l.known.size()==3 and game.gear.visible and b.chests.is_empty(),"store second pick then fulfill chest click")
	_key(KEY_1)
	_key(KEY_K)
	_key(KEY_Q)
	_key(KEY_DELETE)
	_check(game.screen=="library" and l.slots[0]==Book.ARROW,"no combat unequip")
	for i in 70: game._process(0.1)
	_check(game.rest_left()>5.99,"library pauses recovery")
	_key(KEY_K)
	b.step(3)
	b.deal(b.enemies[0],1.0)
	_check(game.rest_left()>5.99,"outgoing damage resets recovery")
	b.stop()
	for u in b.enemies: u.stun=12.0
	b.hero.timer=12.0
	b.step(5.96)
	_check(game.rest_left()>0,"no early equip")
	b.step(0.06)
	_check(game.rest_left()==0,"six seconds restores editing")
	_key(KEY_K)
	_key(KEY_Q)
	_key(KEY_DELETE)
	_check(l.slots[0]<0 and l.known[Book.ARROW]==1,"remove starter without losing its level")
	game._skill_action("select_skill",Book.ARROW)
	_key(KEY_R)
	_check(l.slots[3]==Book.ARROW and l.ranks[3]==1 and l.slots.count(Book.ARROW)==1,"starter on R")
	_key(KEY_R)
	_key(KEY_W)
	_check(l.slots[3]<0 and l.slots[1]==Book.ARROW,"socket swap")
	_key(KEY_ESCAPE)
	game.new_run(19)
	_check(game.loadout.known.size()==1 and game.loadout.slots[0]==Book.ARROW and game.screen=="","new run clears choices")

