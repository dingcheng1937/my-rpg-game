extends SceneTree
## Exercise the actual run model and modal input routing without spending
## real minutes grinding to 25. Cast and hit tests live in skill_runtime_test.
const Main = preload("res://scenes/hunt/main.tscn")
const Run = preload("res://scenes/hunt/loadout.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const AdventureRun = preload("res://scenes/adventure/loadout.gd")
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
	_reroll_rules()
	_controls()
	await _redraw_controls()
	_pair_previews()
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


func _reroll_rules() -> void:
	for seed_value in 12:
		var control := Run.new()
		var run := Run.new()
		var repeat := Run.new()
		for l in [control,run,repeat]:
			l.start_build(seed_value%3,seed_value)
			l.gain_xp(l.Lane.EXPERIENCE.total_xp.back())
			l.draft_skills()
		var index := seed_value%3
		var original := control.choices.duplicate()
		_check(not run.reroll_skill(-1) and not run.reroll_skill(3),"invalid card cannot spend the redraw")
		_check(run.reroll_skill(index) and repeat.reroll_skill(index),"one redraw per run")
		_check(run.choices==repeat.choices and run.choices!=original,"reproducible replacement")
		var new_id := run.choices[index]
		_check(new_id not in original and not run.known.has(new_id) and run.next_requirement(new_id)<=2,
			"fresh, unique and legal for the queued level, not the eventual hero level")
		for i in 3:
			if i!=index: _check(run.choices[i]==original[i],"preserve other cards and order")
		_check(run.pending_levels==control.pending_levels and run.known==control.known and run.fresh_skill<0,
			"redrawing never chooses, levels, or equips")
		_check(not run.reroll_skill(index) and run.rerolls_left==0,"no repeat redraw")
		for l in [control,run]:
			l.choose_skill((index+1)%3)
			l.fresh_skill = -1
			l.draft_skills()
		_check(run.choices==control.choices and not run.reroll_skill(0),"future drafts use their own stream and share the budget")
		var upgrade := control.choices.find(control.slots[0])
		_check(upgrade>=0 and not control.reroll_skill(upgrade) and control.rerolls_left==1,"upgrades protected")
		_check(control.reroll_skill((upgrade+1)%3) and control.choices[upgrade]==control.slots[0],"keep guaranteed upgrade")
	var exhausted := Run.new()
	exhausted.start_build(0,127)
	exhausted.gain_xp(exhausted.Lane.EXPERIENCE.total_xp[1])
	exhausted.draft_skills()
	for id in Book.ALL.size():
		if id not in exhausted.choices: exhausted.known[id] = 1
	var original := exhausted.choices.duplicate()
	_check(not exhausted.reroll_skill(0) and exhausted.reroll_blocker(0).contains("次数保留")
		and exhausted.rerolls_left==1 and exhausted.choices==original,"empty pool keeps the hand and budget")
	var adventure := AdventureRun.new(AdventureRun.Balance.new())
	adventure.start_build(0,127)
	adventure.gain_xp(adventure.Lane.EXPERIENCE.total_xp[1])
	_check(adventure.draft_skills()==original and not adventure.reroll_skill(0) and adventure.rerolls_left==0,
		"adventure keeps the original draft without redraw")


func _key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.shift_pressed = shift
	game._input(event)


func _click(point: Vector2, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)


func _redraw_controls() -> void:
	for mouse in [false,true]:
		game.new_run(19)
		_key(KEY_SPACE)
		var b = game.battle
		var l = game.loadout
		l.gain_xp(l.Lane.EXPERIENCE.total_xp[1])
		game._process(0)
		var original: Array = l.choices.duplicate()
		var streams := [game._draft.state,b._rng.state,l._choice_rng.state,l._reroll_rng.state]
		_check(l.rerolls_left==1 and game.reroll_pending<0,"new run gives a fresh redraw")
		_key(KEY_1,true)
		_key(KEY_2)
		_check(game.reroll_pending==0 and game.screen=="draft" and l.known.size()==1,"confirmation blocks selection")
		_key(KEY_ESCAPE)
		_check(game.reroll_pending<0 and original==l.choices and l.rerolls_left==1
			and l._reroll_rng.state==streams[3],"escape cancels without rolling")
		if mouse:
			await process_frame
			await process_frame
			_click(Vector2(312,600))
			_check(game.reroll_pending==0,"mouse opens confirmation")
			await process_frame
			_click(Vector2(500,407))
			_check(game.reroll_pending<0 and l.rerolls_left==1,"cancel button retains charge")
			await process_frame
			_click(Vector2(312,600))
			_click(Vector2(312,600),true)
			_check(game.reroll_pending<0 and l.rerolls_left==1,"right click cancels")
			await process_frame
			_click(Vector2(312,600))
			await process_frame
			_click(Vector2(750,407))
		else:
			_key(KEY_1,true)
			_key(KEY_ENTER)
		_check(l.rerolls_left==0 and original[0]!=l.choices[0] and b.clock==0 and game.screen=="draft",
			"confirmation rerolls just the card while paused")
		_check([game._draft.state,b._rng.state,l._choice_rng.state]==streams.slice(0,3),"chest, battle and level RNG unchanged")
		var fresh: int = l.choices[0]
		_key(KEY_1,true)
		_check(game.reroll_pending<0 and game.screen=="draft","spent shortcut cannot choose a card")
		_key(KEY_1)
		await process_frame
		var slot := 4 if Book.ALL[fresh].target=="passive" else 1
		_key(game.SLOT_KEYS[slot])
		_check(l.slots[slot]==fresh and l.pending_levels.is_empty() and game.screen=="","equip the redrawn skill and resume")
		var enemy: Dictionary = b.squads[0].members[0]
		game.cursor = enemy.pos + game.field.position + Vector2.UP*24
		_key(KEY_A)
		for frame in 80:
			game._process(0.05)
			if enemy.hp < enemy.max_hp: break
		_check(enemy.hp < enemy.max_hp and l.slots[slot]==fresh,"fight a real camp after the redraw")


func _pair_previews() -> void:
	game.new_run(77)
	var l = game.loadout
	var ui = game.hud
	ui.l = l
	for id in [Book.VOLLEY,Book.SIPHON,Book.SPLASH,Book.BREACH,Book.HUSH]: l.known[id] = 1
	l.claim(55)
	l.claim(142)
	_check(ui._pair_hint(Book.SIPHON,1)=="" and not ui._pair_hint(Book.BREACH,1).contains("勋章"),
		"stored skills and backpack items never imply an active combination")
	l.assign_skill(Book.VOLLEY,4,true)
	l.assign_skill(Book.SIPHON,5,true)
	l.assign_skill(Book.BREACH,1,true)
	_check(ui._pair_hint(Book.VOLLEY,1).contains("饮锋") and ui._pair_hint(Book.ARROW,1).contains("破隙"),
		"equipped complementary skills are recognized")
	l.equip(l.bag.find_custom(func(p): return p.item==55),0)
	l.equip(l.bag.find_custom(func(p): return p.item==142),1)
	_check(ui._pair_hint(Book.SIPHON,1).contains("20%") and ui._swap_hint(Book.SPLASH,5).contains("20% → 15%"),
		"preview keeps mask leech when siphon is replaced")
	_check(ui._pair_hint(Book.BREACH,1).contains("不叠加") and ui._swap_hint(Book.HUSH,1).contains("自身也降 7 甲"),
		"preview warns that the medallion replaces rather than stacks with breach")
	l.unequip(0)
	l.unequip(1)
	_check(ui._swap_hint(Book.SPLASH,5).contains("5% → 0%") and not ui._swap_hint(Book.HUSH,1).contains("勋章"),
		"removing equipment immediately updates the comparison")
	for row: Dictionary in Book.ALL:
		_check(ui._wrap(row.desc,260,14).size()<=4,"draft description fits without covering stats: "+row.name)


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

